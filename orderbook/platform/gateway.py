"""OrderBook(); gateway.

The platform around the C++ engine. It:

  - runs the engine as a child process and talks to it over a pipe, one line per
    command in and one line per event out;
  - checks every order from the web page before the engine sees it, and gives it
    its order id;
  - keeps a live picture of each market (book, trades, candles, volume) built
    only from what the engine says;
  - writes accounts, orders, trades and the full event log to PostgreSQL, in
    batches, after the fact, so the database is never in the engine's way;
  - pushes changes to every open page ten times a second.

Nothing here decides a trade. The engine is the only authority; this is plumbing.

    python gateway.py --engine ../reference/build/orderbook --database postgresql://localhost/orderbook
"""

from __future__ import annotations

import argparse
import asyncio
import contextlib
import datetime
import json
import logging
import time
from collections import deque
from pathlib import Path

import uvicorn
from fastapi import FastAPI, WebSocket, WebSocketDisconnect
from fastapi.responses import FileResponse, JSONResponse

from simulator import Simulator

HERE = Path(__file__).parent
log = logging.getLogger("gateway")

TICK_SECONDS = 0.1       # how often pages are sent what changed
BOOK_DEPTH = 14          # price levels shown on each side
# Candle widths in seconds, and how many of each to keep: 5 s, 1 min, 15 min, 1 h, 1 day.
INTERVALS = {5: 720, 60: 1500, 900: 1200, 3600: 1200, 86400: 400}
MAX_QUANTITY = 1_000_000_000


def to_wire(pence: int) -> str:
    """Whole pence as the engine writes money: 1005 -> "10.05"."""
    return f"{pence // 100}.{pence % 100:02d}"


def from_wire(text: str) -> int:
    """Money as the engine writes it, back to whole pence: "10.05" -> 1005. No floats."""
    pounds, _, pence = text.partition(".")
    return int(pounds) * 100 + int((pence + "00")[:2])
MAX_PRICE = 1_000_000_000


class Store:
    """PostgreSQL, written in batches a few times a second. Optional: with no
    database URL the platform still runs, and remembers nothing but the journal."""

    def __init__(self, url: str | None):
        self.url = url
        self.connection = None
        self.rows: list[tuple[str, tuple]] = []      # waiting to be written
        self.events: list[tuple] = []                # the event log, written by COPY
        self.task: asyncio.Task | None = None
        self.written = 0

    @property
    def connected(self) -> bool:
        return self.connection is not None

    async def open(self) -> None:
        if not self.url:
            log.warning("no --database given: running without PostgreSQL")
            return
        import psycopg

        self.connection = await psycopg.AsyncConnection.connect(self.url, autocommit=False)
        async with self.connection.cursor() as cursor:
            await cursor.execute((HERE / "schema.sql").read_text())
        await self.connection.commit()
        self.task = asyncio.create_task(self._write_forever())

    def write(self, sql: str, row: tuple) -> None:
        if self.connected:
            self.rows.append((sql, row))

    def log_event(self, at: float, direction: str, line: str) -> None:
        if self.connected:
            self.events.append((datetime.datetime.fromtimestamp(at, datetime.timezone.utc),
                                direction, line))

    async def fetch(self, sql: str, row: tuple = ()) -> list[tuple]:
        if not self.connected:
            return []
        async with self.connection.cursor() as cursor:
            await cursor.execute(sql, row)
            rows = await cursor.fetchall()
        await self.connection.commit()
        return rows

    async def _write_forever(self) -> None:
        while True:
            await asyncio.sleep(0.05)
            await self.flush()

    async def flush(self) -> None:
        """One transaction for everything that has built up. The event log goes in
        by COPY, the fastest way into PostgreSQL. The rest is grouped by statement,
        inserts before updates, so an order always exists before it is updated."""
        rows, self.rows = self.rows, []
        events, self.events = self.events, []
        if not rows and not events:
            return
        grouped: dict[str, list[tuple]] = {}
        for sql, row in rows:
            grouped.setdefault(sql, []).append(row)
        try:
            async with self.connection.cursor() as cursor:
                if events:
                    async with cursor.copy("copy events (at, direction, line) from stdin") as copy:
                        for event in events:
                            await copy.write_row(event)
                for sql in sorted(grouped, key=lambda sql: not sql.startswith("insert")):
                    await cursor.executemany(sql, grouped[sql])
            await self.connection.commit()
            self.written += len(rows) + len(events)
        except Exception:
            log.exception("database write failed; %d rows dropped", len(rows) + len(events))
            await self.connection.rollback()

    async def close(self) -> None:
        if not self.connected:
            return
        if self.task:
            self.task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await self.task
        await self.flush()
        await self.connection.close()
        self.connection = None


class Market:
    """Everything the page shows for one stock, built from engine output."""

    def __init__(self, name: str, tick: int, reference: int):
        self.name = name
        self.tick = tick
        self.reference = reference           # price the session started from
        self.bids: list[list[int]] = []      # [price, volume], best first
        self.asks: list[list[int]] = []
        self.last: int | None = None
        self.high: int | None = None
        self.low: int | None = None
        self.volume = 0                      # shares traded this session
        self.turnover = 0                    # pence traded this session
        self.trade_count = 0
        self.trades: deque = deque(maxlen=60)
        self.candles = {width: deque(maxlen=keep) for width, keep in INTERVALS.items()}
        self.dirty = False
        self.book_changed = False

    def on_trade(self, price: int, quantity: int, taker_side: str, now: float) -> dict:
        self.last = price
        self.high = price if self.high is None else max(self.high, price)
        self.low = price if self.low is None else min(self.low, price)
        self.volume += quantity
        self.turnover += price * quantity
        self.trade_count += 1

        # One trade lands in one candle of every width.
        for width, candles in self.candles.items():
            start = int(now // width) * width
            if candles and candles[-1]["t"] == start:
                candle = candles[-1]
                candle["h"] = max(candle["h"], price)
                candle["l"] = min(candle["l"], price)
                candle["c"] = price
                candle["v"] += quantity
            else:
                candles.append({"t": start, "o": price, "h": price, "l": price, "c": price,
                                "v": quantity})

        trade = {"t": now, "price": price, "quantity": quantity, "side": taker_side}
        self.trades.appendleft(trade)
        self.dirty = True
        return trade

    def new_session(self) -> None:
        """Start the day's figures again; the candles and the last price carry on."""
        if self.last is not None:
            self.reference = self.last
        self.high = self.low = None
        self.volume = self.turnover = self.trade_count = 0
        self.trades.clear()

    def stats(self) -> dict:
        return {
            "last": self.last, "reference": self.reference, "high": self.high, "low": self.low,
            "volume": self.volume, "turnover": self.turnover, "trades": self.trade_count,
            "vwap": round(self.turnover / self.volume) if self.volume else None,
        }

    def snapshot(self) -> dict:
        return {"name": self.name, "tick": self.tick, "bids": self.bids, "asks": self.asks,
                "stats": self.stats(), "trades": list(self.trades),
                "candles": {width: list(candles) for width, candles in self.candles.items()}}


class Gateway:
    def __init__(self, arguments: argparse.Namespace):
        self.arguments = arguments
        self.config = json.loads(Path(arguments.config).read_text())
        self.store = Store(arguments.database)
        self.process: asyncio.subprocess.Process | None = None
        self.markets = {s["name"]: Market(s["name"], s["tick"], s["start"])
                        for s in self.config["symbols"]}
        self.accounts = {a["id"]: {"id": a["id"], "name": a["name"], "kind": a["kind"],
                                   "balances": {}} for a in self.config["accounts"]}
        self.orders: dict[int, dict] = {}        # open orders only
        self.pending: dict[int, dict] = {}       # sent, not yet accepted or rejected
        self.next_order_id = 1
        self.sockets: set[WebSocket] = set()
        self.dirty_accounts: set[int] = set()
        self.new_trades: dict[str, list] = {}
        self.notices: list[dict] = []
        self.sent_at: deque = deque()            # (order id, time sent), for latency
        self.round_trip_us: deque = deque(maxlen=500)
        self.commands = 0
        self.clock = time.time                   # history is built on a simulated clock
        self.tasks: list[asyncio.Task] = []
        self.simulator = Simulator(self)

    # ---- starting and stopping -------------------------------------------------

    async def start(self) -> None:
        await self.store.open()
        for account in self.accounts.values():
            self.store.write("insert into accounts (id, name, kind) values (%s, %s, %s) "
                             "on conflict (id) do update set name = excluded.name",
                             (account["id"], account["name"], account["kind"]))

        journal = Path(self.arguments.journal)
        journal.parent.mkdir(parents=True, exist_ok=True)
        fresh = not journal.exists() or journal.stat().st_size == 0
        if not fresh:
            self.next_order_id = last_order_id(journal) + 1
            await self.restore_from_store()

        self.process = await asyncio.create_subprocess_exec(
            self.arguments.engine, "--journal", str(journal),
            stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE,
            limit=1 << 22)
        log.info("engine started: %s (pid %d)", self.arguments.engine, self.process.pid)

        if fresh:
            self.seed()
            if self.arguments.history > 0:
                from history import History
                await History(self).build(self.arguments.history)
        for name in self.markets:
            self.send(f"BOOK {name} {BOOK_DEPTH}", journalled=False)
        for account in self.accounts:
            self.send(f"ACCOUNT {account}", journalled=False)

        self.tasks = [asyncio.create_task(self.read_engine()),
                      asyncio.create_task(self.tick_forever())]

    def seed(self) -> None:
        """First run only: list the stocks and fund the accounts. These commands go
        into the journal like any other, so a replay rebuilds them too."""
        for symbol in self.config["symbols"]:
            self.send(f"SYMBOL {symbol['name']} {to_wire(symbol['tick'])}")
        for account in self.config["accounts"]:
            self.send(f"DEPOSIT {account['id']} GBP {to_wire(account['cash'])}")
            for symbol in self.config["symbols"]:
                self.send(f"DEPOSIT {account['id']} {symbol['name']} {account['shares']}")

    async def restore_from_store(self) -> None:
        """After a restart the engine rebuilds itself from its journal. The page's
        view of open orders and of the day so far comes back from PostgreSQL."""
        rows = await self.store.fetch(
            "select id, account, symbol, side, type, price, quantity, filled, status "
            "from orders where status in ('NEW', 'PARTIAL')")
        for id_, account, symbol, side, type_, price, quantity, filled, status in rows:
            self.orders[id_] = {"id": id_, "account": account, "symbol": symbol, "side": side,
                                "type": type_, "price": price, "quantity": quantity,
                                "filled": filled, "status": status}
        rows = await self.store.fetch(
            "select symbol, price, quantity, taker_side, extract(epoch from at) from trades order by id")
        midnight = time.time() - time.time() % 86400
        today = False
        for symbol, price, quantity, side, at in rows:
            if not today and float(at) >= midnight:
                today = True
                for market in self.markets.values():
                    market.new_session()
            if symbol in self.markets:
                self.markets[symbol].on_trade(price, quantity, side, float(at))
        if not today:
            for market in self.markets.values():
                market.new_session()
        log.info("restored %d open orders from the database", len(self.orders))

    async def stop(self) -> None:
        await self.simulator.stop()
        for task in self.tasks:
            task.cancel()
        if self.process:
            # Closing the engine's input is how it is asked to stop: it sees
            # end-of-file, flushes its journal and exits.
            self.process.stdin.close()
            with contextlib.suppress(asyncio.TimeoutError):
                await asyncio.wait_for(self.process.wait(), 5)
            log.info("engine stopped with code %s", self.process.returncode)
        await self.store.close()

    # ---- to the engine ---------------------------------------------------------

    def send(self, line: str, journalled: bool = True) -> None:
        self.process.stdin.write(line.encode() + b"\n")
        self.commands += 1
        if journalled:
            self.store.log_event(self.clock(), "IN", line)

    def submit_order(self, account: int, symbol: str, side: str, quantity: int,
                     price: int | None, immediate_or_cancel: bool = False) -> int:
        """The one way in for every order: the web page and the simulator both call
        this. The checks here are about shape; the engine does the real ones."""
        market = self.markets.get(symbol)
        if market is None:
            raise ValueError("Unknown stock")
        if account not in self.accounts:
            raise ValueError("Unknown account")
        if side not in ("BUY", "SELL"):
            raise ValueError("Side must be BUY or SELL")
        if not isinstance(quantity, int) or isinstance(quantity, bool) or not 0 < quantity <= MAX_QUANTITY:
            raise ValueError("Quantity must be a whole number above zero")
        if price is not None and (not isinstance(price, int) or isinstance(price, bool)
                                  or not 0 < price <= MAX_PRICE):
            raise ValueError("Price must be a whole number of pence above zero")

        order_id = self.next_order_id
        self.next_order_id += 1
        self.pending[order_id] = {
            "id": order_id, "account": account, "symbol": symbol, "side": side,
            "type": "MARKET" if price is None else "LIMIT", "price": price,
            "quantity": quantity, "filled": 0, "status": "NEW"}

        priced = "MARKET" if price is None else to_wire(price)
        self.sent_at.append((order_id, time.perf_counter()))
        keyword = " IOC" if immediate_or_cancel and price is not None else ""
        self.send(f"{side} {order_id} {account} {symbol} {quantity} {priced}{keyword}")
        return order_id

    def cancel_order(self, order_id: int, account: int) -> None:
        order = self.orders.get(order_id)
        if order is None or order["account"] != account:
            raise ValueError("No such open order")
        self.send(f"CANCEL {order_id} {account} {order['symbol']}")

    # ---- from the engine -------------------------------------------------------

    async def read_engine(self) -> None:
        while True:
            raw = await self.process.stdout.readline()
            if not raw:
                log.error("engine closed its output")
                return
            line = raw.decode().rstrip("\n")
            try:
                self.on_line(line)
            except Exception:
                log.exception("could not handle engine line: %s", line)

    def on_line(self, line: str) -> None:
        fields = line.split(" ")
        kind = fields[0]

        if kind == "BOOK":
            self.on_book(fields)
            return
        if kind == "ACCOUNT":
            self.on_account(fields)
            return

        self.store.log_event(self.clock(), "OUT", line)

        if kind == "ACCEPTED":
            order_id = int(fields[1])
            self.note_round_trip(order_id)
            order = self.pending.pop(order_id, None)
            if order:
                self.orders[order_id] = order
                self.dirty_accounts.add(order["account"])
                self.markets[order["symbol"]].dirty = True
                self.store.write(
                    "insert into orders (id, account, symbol, side, type, price, quantity, status) "
                    "values (%s, %s, %s, %s, %s, %s, %s, 'NEW') on conflict (id) do nothing",
                    (order_id, order["account"], order["symbol"], order["side"], order["type"],
                     order["price"], order["quantity"]))
        elif kind == "REJECTED":
            order_id, account, reason = int(fields[1]), int(fields[2]), fields[3]
            self.note_round_trip(order_id)
            order = self.pending.pop(order_id, None)
            self.notices.append({"account": account, "id": order_id, "kind": "rejected",
                                 "reason": reason})
            if order:
                self.store.write(
                    "insert into orders (id, account, symbol, side, type, price, quantity, status, reason) "
                    "values (%s, %s, %s, %s, %s, %s, %s, 'REJECTED', %s) on conflict (id) do nothing",
                    (order_id, account, order["symbol"], order["side"], order["type"],
                     order["price"], order["quantity"], reason))
        elif kind == "TRADE":
            self.on_trade(fields)
        elif kind == "CANCELLED":
            order_id, account, reason = int(fields[1]), int(fields[2]), fields[5]
            order = self.orders.pop(order_id, None)
            self.dirty_accounts.add(account)
            if order:
                self.markets[order["symbol"]].dirty = True
            if reason != "REQUESTED":
                self.notices.append({"account": account, "id": order_id, "kind": "cancelled",
                                     "reason": reason})
            self.store.write("update orders set status = 'CANCELLED', reason = %s where id = %s",
                             (reason, order_id))
        elif kind == "CANCEL_REJECTED":
            self.notices.append({"account": int(fields[2]), "id": int(fields[1]),
                                 "kind": "cancel rejected", "reason": fields[3]})
        elif kind == "ERROR":
            log.warning("engine: %s", line)

    def on_trade(self, fields: list[str]) -> None:
        symbol, price, quantity = fields[1], from_wire(fields[2]), int(fields[3])
        maker_order, taker_order = int(fields[4]), int(fields[5])
        maker_account, taker_account, taker_side = int(fields[6]), int(fields[7]), fields[8]

        now = self.clock()
        trade = self.markets[symbol].on_trade(price, quantity, taker_side, now)
        self.new_trades.setdefault(symbol, []).append(trade)
        self.dirty_accounts.update((maker_account, taker_account))

        for order_id in (maker_order, taker_order):
            order = self.orders.get(order_id)
            if order is None:
                continue
            order["filled"] += quantity
            order["status"] = "FILLED" if order["filled"] >= order["quantity"] else "PARTIAL"
            self.store.write("update orders set filled = %s, status = %s where id = %s",
                             (order["filled"], order["status"], order_id))
            if order["status"] == "FILLED":
                del self.orders[order_id]

        self.store.write(
            "insert into trades (symbol, price, quantity, maker_order, taker_order, maker_account, "
            "taker_account, taker_side, at) values (%s, %s, %s, %s, %s, %s, %s, %s, to_timestamp(%s))",
            (symbol, price, quantity, maker_order, taker_order, maker_account, taker_account,
             taker_side, now))

    def on_book(self, fields: list[str]) -> None:
        # BOOK PEN LAST 10.10 VOLUME 150 BIDS 9.90x100 ... ASKS 10.10x50 ...
        market = self.markets.get(fields[1])
        if market is None:
            return
        asks_at = fields.index("ASKS")
        market.bids = [[from_wire(p), int(v)] for p, v in (f.split("x") for f in fields[7:asks_at])]
        market.asks = [[from_wire(p), int(v)] for p, v in (f.split("x") for f in fields[asks_at + 1:])]
        market.book_changed = True

    def on_account(self, fields: list[str]) -> None:
        # ACCOUNT 1 GBP 8495.00 0.00 PEN 150 0 ...   (cash in pounds, shares as counts)
        account = self.accounts.get(int(fields[1]))
        if account is None:
            return
        balances = {}
        for i in range(2, len(fields) - 2, 3):
            read = from_wire if fields[i] == "GBP" else int
            balances[fields[i]] = [read(fields[i + 1]), read(fields[i + 2])]
            self.store.write(
                "insert into balances (account, asset, available, reserved) values (%s, %s, %s, %s) "
                "on conflict (account, asset) do update set available = excluded.available, "
                "reserved = excluded.reserved, updated_at = now()",
                (account["id"], fields[i], *balances[fields[i]]))
        account["balances"] = balances
        account["changed"] = True

    def note_round_trip(self, order_id: int) -> None:
        while self.sent_at and self.sent_at[0][0] <= order_id:
            sent_id, sent = self.sent_at.popleft()
            if sent_id == order_id:
                self.round_trip_us.append((time.perf_counter() - sent) * 1e6)

    # ---- to the pages ----------------------------------------------------------

    async def tick_forever(self) -> None:
        """Ten times a second: ask the engine for a fresh book and balances where
        something changed, and send every page what is new. Real market data is
        throttled the same way; no screen needs every single update."""
        while True:
            await asyncio.sleep(TICK_SECONDS)
            try:
                await self.tick()
            except Exception:
                log.exception("tick failed")

    async def tick(self) -> None:
        message: dict = {"type": "tick"}

        books = {}
        for market in self.markets.values():
            if market.book_changed:
                market.book_changed = False
                books[market.name] = {"bids": market.bids, "asks": market.asks}
        if books:
            message["books"] = books

        if self.new_trades:
            message["trades"] = self.new_trades
            message["stats"] = {name: self.markets[name].stats() for name in self.new_trades}
            message["candles"] = {name: {width: candles[-1] for width, candles in
                                         self.markets[name].candles.items()}
                                  for name in self.new_trades}
            self.new_trades = {}

        changed = [a for a in self.accounts.values() if a.pop("changed", False)]
        if changed:
            message["accounts"] = {a["id"]: a["balances"] for a in changed}
            message["orders"] = {a["id"]: self.open_orders(a["id"]) for a in changed
                                 if a["kind"] == "human"}
        if self.notices:
            message["notices"] = self.notices
            self.notices = []

        # Ask for what has changed since the last tick; the answers arrive before
        # the next one.
        for market in self.markets.values():
            if market.dirty:
                market.dirty = False
                self.send(f"BOOK {market.name} {BOOK_DEPTH}", journalled=False)
        for account in self.dirty_accounts:
            self.send(f"ACCOUNT {account}", journalled=False)
        self.dirty_accounts = set()

        await self.process.stdin.drain()
        message["engine"] = self.engine_status()
        await self.broadcast(message)

    def engine_status(self) -> dict:
        trips = sorted(self.round_trip_us)
        return {
            "commands": self.commands,
            "round_trip_us": round(trips[len(trips) // 2]) if trips else None,
            "database": self.store.connected,
            "rows": self.store.written,
            "simulator": self.simulator.scenario,
        }

    def open_orders(self, account: int) -> list[dict]:
        return sorted((o for o in self.orders.values() if o["account"] == account),
                      key=lambda o: -o["id"])

    def hello(self) -> dict:
        return {
            "type": "hello",
            "markets": {name: market.snapshot() for name, market in self.markets.items()},
            "accounts": [{"id": a["id"], "name": a["name"], "kind": a["kind"],
                          "balances": a["balances"]} for a in self.accounts.values()],
            "orders": {a["id"]: self.open_orders(a["id"]) for a in self.accounts.values()
                       if a["kind"] == "human"},
            "engine": self.engine_status(),
            "scenarios": self.simulator.scenarios(),
        }

    async def broadcast(self, message: dict) -> None:
        if not self.sockets:
            return
        text = json.dumps(message, separators=(",", ":"))
        for socket in list(self.sockets):
            try:
                await socket.send_text(text)
            except Exception:
                self.sockets.discard(socket)

    async def on_message(self, socket: WebSocket, message: dict) -> None:
        """A message from a page. Untrusted: every field is checked before use."""
        kind = message.get("type")
        try:
            if kind == "order":
                price = message.get("price")
                order_id = self.submit_order(int(message["account"]), str(message["symbol"]),
                                             str(message["side"]), message["quantity"], price,
                                             bool(message.get("immediate_or_cancel")))
                await socket.send_text(json.dumps({"type": "sent", "id": order_id}))
            elif kind == "cancel":
                self.cancel_order(int(message["id"]), int(message["account"]))
            elif kind == "scenario":
                await self.simulator.set_scenario(str(message["name"]),
                                                  str(message.get("symbol", "")))
            else:
                raise ValueError("Unknown message")
        except (KeyError, TypeError, ValueError) as error:
            await socket.send_text(json.dumps({"type": "error", "message": str(error)}))


def last_order_id(journal: Path) -> int:
    """The highest order id in the journal, so new ids carry on above it."""
    highest = 0
    with journal.open() as lines:
        for line in lines:
            if line.startswith(("BUY ", "SELL ")):
                highest = max(highest, int(line.split(" ", 2)[1]))
    return highest


def build_app(arguments: argparse.Namespace) -> FastAPI:
    gateway = Gateway(arguments)

    @contextlib.asynccontextmanager
    async def lifespan(_: FastAPI):
        await gateway.start()
        yield
        await gateway.stop()

    app = FastAPI(lifespan=lifespan)
    app.state.gateway = gateway

    @app.get("/")
    async def page():
        return FileResponse(HERE / "static" / "index.html", headers={"Cache-Control": "no-store"})

    @app.get("/api/state")
    async def state():
        return JSONResponse(gateway.hello())

    @app.websocket("/ws")
    async def socket(websocket: WebSocket):
        await websocket.accept()
        await websocket.send_text(json.dumps(gateway.hello(), separators=(",", ":")))
        gateway.sockets.add(websocket)
        try:
            while True:
                text = await websocket.receive_text()
                try:
                    message = json.loads(text)
                    if not isinstance(message, dict):
                        raise ValueError
                except ValueError:
                    await websocket.send_text(json.dumps({"type": "error", "message": "Not JSON"}))
                    continue
                await gateway.on_message(websocket, message)
        except WebSocketDisconnect:
            pass
        finally:
            gateway.sockets.discard(websocket)

    return app


def main() -> None:
    parser = argparse.ArgumentParser(description="OrderBook(); gateway")
    parser.add_argument("--engine", default=str(HERE.parent / "reference" / "build" / "orderbook"),
                        help="path to the C++ engine you built")
    parser.add_argument("--journal", default=str(HERE / "data" / "orderbook.journal"))
    parser.add_argument("--database", default=None,
                        help="PostgreSQL URL, e.g. postgresql://localhost/orderbook")
    parser.add_argument("--config", default=str(HERE / "config.json"))
    parser.add_argument("--history", type=int, default=0, metavar="WEEKS",
                        help="on a first run, trade this many weeks of simulated history first")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8000)
    arguments = parser.parse_args()

    logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
    uvicorn.run(build_app(arguments), host=arguments.host, port=arguments.port, log_level="warning")


if __name__ == "__main__":
    main()
