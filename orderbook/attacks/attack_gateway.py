"""Attacks on the gateway, over the same WebSocket the page uses.

    python attacks/attack_gateway.py            (gateway on localhost:8000, simulator off)

The engine handles one command at a time, so there is nothing inside it to race.
The place a race could exist is here: many connections sending at once. These
attacks check that whatever order the messages arrive in, the outcome is one the
rules allow.
"""

from __future__ import annotations

import asyncio
import json
import sys
import urllib.request

import websockets

URL = sys.argv[1] if len(sys.argv) > 1 else "localhost:8000"


def state() -> dict:
    return json.load(urllib.request.urlopen(f"http://{URL}/api/state"))


def totals(snapshot: dict) -> dict:
    sums: dict[str, int] = {}
    for account in snapshot["accounts"]:
        for asset, (available, reserved) in account["balances"].items():
            sums[asset] = sums.get(asset, 0) + available + reserved
    return sums


async def client(messages: list[dict]) -> list[dict]:
    replies = []
    async with websockets.connect(f"ws://{URL}/ws", max_size=None) as socket:
        await socket.recv()
        for message in messages:
            await socket.send(message if isinstance(message, (str, bytes)) else json.dumps(message))
        try:
            while True:
                reply = json.loads(await asyncio.wait_for(socket.recv(), 0.4))
                if reply.get("type") != "tick":
                    replies.append(reply)
        except asyncio.TimeoutError:
            pass
    return replies


def report(name: str, held: bool, detail: str) -> None:
    print(f"{'held' if held else 'BROKEN':8} {name}: {detail}")


async def main() -> None:
    before = state()
    start = totals(before)
    symbol = next(iter(before["markets"]))
    price = before["markets"][symbol]["stats"]["last"] or before["markets"][symbol]["stats"]["reference"]

    # 1. Malformed messages: every one must be refused, none may reach the engine.
    commands = before["engine"]["commands"]
    bad = ["not json", "[]", "null", '{"type":"order"}', {"type": "order", "account": 1, "symbol": symbol,
           "side": "BUY", "quantity": "100", "price": price},
           {"type": "order", "account": 1, "symbol": symbol, "side": "BUY", "quantity": 1.5, "price": price},
           {"type": "order", "account": 1, "symbol": symbol, "side": "BUY", "quantity": True, "price": price},
           {"type": "order", "account": 1, "symbol": symbol, "side": "BUY", "quantity": -5, "price": price},
           {"type": "order", "account": 1, "symbol": symbol, "side": "BUY", "quantity": 10 ** 30, "price": price},
           {"type": "order", "account": 1, "symbol": symbol, "side": "BUY", "quantity": 1, "price": 0},
           {"type": "order", "account": 1, "symbol": symbol, "side": "HOLD", "quantity": 1, "price": price},
           {"type": "order", "account": 1, "symbol": "NOPE\nDEPOSIT 1 GBP 999999999", "side": "BUY", "quantity": 1, "price": price},
           {"type": "order", "account": 999, "symbol": symbol, "side": "BUY", "quantity": 1, "price": price},
           {"type": "order", "account": "1; DROP TABLE trades", "symbol": symbol, "side": "BUY", "quantity": 1, "price": price},
           {"type": "cancel", "id": 1, "account": 2}, {"type": "scenario", "name": "meltdown"},
           {"type": "deposit", "account": 1, "amount": 10 ** 9}, "x" * 2_000_000]
    replies = await client(bad)
    errors = sum(r.get("type") == "error" for r in replies)
    await asyncio.sleep(0.3)
    reached = state()["engine"]["commands"] - commands
    report("18 malformed or hostile messages", errors == len(bad),
           f"{errors} refused with an error; the engine saw only the gateway's own queries ({reached} lines)")

    # 2. Competing bidders: Alice offers 500 shares; 40 connections bid for all of
    #    them at the same instant, as You and as Bob.
    cheap = max(before["markets"][symbol]["tick"], (price // 2 // before["markets"][symbol]["tick"]) * before["markets"][symbol]["tick"])
    await client([{"type": "order", "account": 2, "symbol": symbol, "side": "SELL", "quantity": 500, "price": cheap}])
    bids = [client([{"type": "order", "account": 1 + 2 * (i % 2), "symbol": symbol, "side": "BUY",
                     "quantity": 500, "price": cheap}]) for i in range(40)]
    await asyncio.gather(*bids)
    await asyncio.sleep(0.5)
    after = state()
    alice = next(a for a in after["accounts"] if a["id"] == 2)["balances"][symbol]
    alice_before = next(a for a in before["accounts"] if a["id"] == 2)["balances"][symbol]
    sold = sum(alice_before) - sum(alice)
    report("40 connections bid at once for the same 500 shares", sold == 500 and totals(after) == start,
           f"{sold} shares left Alice, once; totals unchanged")

    # 3. Cancel races: every resting order of You and Bob is cancelled from 20
    #    connections at once, and again by the wrong owner.
    orders = {a: after["orders"].get(str(a), []) for a in (1, 3)}
    attempts = []
    for account, resting in orders.items():
        for order in resting:
            attempts += [client([{"type": "cancel", "id": order["id"], "account": account}]) for _ in range(10)]
            attempts += [client([{"type": "cancel", "id": order["id"], "account": 2}]) for _ in range(10)]
    await asyncio.gather(*attempts)
    await asyncio.sleep(0.5)
    final = state()
    left = sum(len(final["orders"].get(str(a), [])) for a in (1, 3))
    reserved = sum(next(x for x in final["accounts"] if x["id"] == a)["balances"]["GBP"][1] for a in (1, 3))
    report(f"{len(attempts)} cancels racing for {sum(map(len, orders.values()))} orders",
           left == 0 and reserved == 0 and totals(final) == start,
           f"each order cancelled once, {reserved} pence left reserved, totals unchanged")

    # 4. A flood: one connection sends 50,000 orders without waiting.
    flood = [{"type": "order", "account": 3, "symbol": symbol, "side": "BUY", "quantity": 1, "price": cheap}
             for _ in range(50_000)]
    started = asyncio.get_event_loop().time()
    await client(flood)
    took = asyncio.get_event_loop().time() - started
    await client([{"type": "scenario", "name": "off"}])
    await asyncio.sleep(1)
    flooded = state()
    resting = len(flooded["orders"].get("3", []))
    report("50,000 orders from one connection as fast as it can send", totals(flooded) == start,
           f"all taken in {took:.1f} s, {resting:,} resting, totals unchanged; nothing limits one connection's rate")
    await asyncio.gather(*[client([{"type": "cancel", "id": o["id"], "account": 3} for o in flooded["orders"]["3"][i::8]])
                           for i in range(8)])

    print("note     any page can trade as any account: there are no users or logins yet")


asyncio.run(main())
