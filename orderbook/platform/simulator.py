"""Market simulator: synthetic traders that give the exchange a market to run.

These are stand-ins until the C++ bots exist. They trade through the gateway's
submit_order(), the same door the web page uses; nothing here touches the engine.

Three kinds of trader:

  makers  quote bids and asks around what they believe the stock is worth, and earn
          the spread. Their belief moves with the trades they see: selling pushes
          it down, buying pushes it up, and with no new pressure it drifts back
          towards the stock's true worth. When the price is moving fast they quote
          wider and smaller.
  flow    ordinary buyers and sellers arriving at random. They lean towards value:
          the further the price is below what the stock is worth, the more of them
          buy.
  fund    one large account that acts only in a scenario.

Scenarios, each a compressed version of something that has happened:

  crash    6 May 2010, the "Flash Crash". A fund sold 75,000 E-mini S&P futures
           (about $4.1 billion) through an algorithm told to sell 9% of the
           previous minute's volume, with no limit on price or time. As prices
           fell, market makers widened their quotes or withdrew. The Dow fell
           about 9% and recovered most of it within twenty minutes.
  squeeze  January 2021, GameStop. A crowd of buyers kept lifting the offer in a
           stock with few shares for sale, and short sellers buying back added to
           it. It closed near $17 at the start of the month and touched $483 on
           the 28th, then fell back.
  news     A surprise announcement. What the stock is worth changes in an instant,
           and every quote in the book is suddenly at the wrong price.
"""

from __future__ import annotations

import asyncio
import contextlib
import math
import random
import time
from collections import deque

STEP_SECONDS = 0.1
IMPACT = 0.0000045      # how far one traded share moves the makers' belief, as a fraction
REVERSION = 0.012       # how much of the gap back to true worth closes each step
PARTICIPATION = 0.09    # the fund's share of recent volume in a crash, as in 2010
SCENARIO_SECONDS = 30   # how long the pressure lasts; the market is then left to recover


class Simulator:
    def __init__(self, gateway):
        self.gateway = gateway
        self.scenario = "off"
        self.target = ""                    # the stock a scenario acts on
        self.scenario_started = 0.0
        self.task: asyncio.Task | None = None
        self.random = random.Random(7)
        accounts = gateway.config["accounts"]
        self.makers = [a["id"] for a in accounts if a["kind"] == "maker"]
        self.flow = [a["id"] for a in accounts if a["kind"] == "flow"]
        self.fund = next((a["id"] for a in accounts if a["kind"] == "fund"), None)
        names = [s["name"] for s in gateway.config["symbols"]]
        # What each stock is really worth, and what the makers currently believe.
        self.worth = {s["name"]: float(s["start"]) for s in gateway.config["symbols"]}
        self.belief = dict(self.worth)
        self.seen_trades = {name: 0 for name in names}
        self.history = {name: deque(maxlen=30) for name in names}       # three seconds of prices
        self.volume = {name: deque(maxlen=10) for name in names}        # one second of volume

    def scenarios(self) -> list[dict]:
        return [{"name": "off", "label": "Off"}, {"name": "calm", "label": "Calm"},
                {"name": "crash", "label": "Flash crash"}, {"name": "squeeze", "label": "Squeeze"},
                {"name": "news", "label": "News shock"}]

    async def set_scenario(self, name: str, symbol: str) -> None:
        if name not in {s["name"] for s in self.scenarios()}:
            raise ValueError("Unknown scenario")
        if name == "off":
            await self.stop()
            return
        if self.task is None:
            # Start from the market as it stands, not from where it was last time.
            for market in self.gateway.markets.values():
                if market.last is not None:
                    self.worth[market.name] = self.belief[market.name] = float(market.last)
                self.seen_trades[market.name] = market.trade_count
            self.task = asyncio.create_task(self.run())
        self.scenario = name
        self.target = symbol if symbol in self.worth else next(iter(self.worth))
        self.scenario_started = time.time()
        if name == "news":
            # Good or bad, at random: worth jumps 8% one way, and makers hear at once.
            self.worth[self.target] *= self.random.choice((0.92, 1.08))
            self.belief[self.target] = self.worth[self.target]

    async def stop(self) -> None:
        self.scenario = "off"
        if self.task:
            self.task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await self.task
            self.task = None
        # Leave a clean book behind.
        for order in list(self.gateway.orders.values()):
            if order["account"] in self.makers or order["account"] in self.flow:
                with contextlib.suppress(ValueError):
                    self.gateway.cancel_order(order["id"], order["account"])

    async def run(self) -> None:
        step = 0
        while True:
            self.step(step, time.time() - self.scenario_started)
            step += 1
            await asyncio.sleep(STEP_SECONDS)

    def step(self, step: int, elapsed: float, history: bool = False) -> None:
        """One beat of the market. Live, a beat is a tenth of a second. When history
        is being built a beat stands for a whole minute, so more ordinary orders
        arrive in each one and belief follows worth closely."""
        for name, market in self.gateway.markets.items():
            if not history:
                self.worth[name] *= math.exp(self.random.gauss(0, 0.0003))   # slow drift
            self.learn_from_trades(name, market, 0.5 if history else REVERSION)
            self.history[name].append(self.price(name))

            for i, maker in enumerate(self.makers):
                if (step + i) % 3 == 0:                  # the makers take turns to requote
                    self.requote(maker, name, market)
            for _ in range(3 if history else 1):
                self.ordinary_flow(name, market)

        if history:
            return
        if elapsed <= SCENARIO_SECONDS:
            if self.scenario == "crash":
                self.crash()
            elif self.scenario == "squeeze":
                self.squeeze(elapsed)
        elif self.scenario != "calm" and elapsed > SCENARIO_SECONDS + 45:
            self.scenario = "calm"

    # ---- what the traders can see ----------------------------------------------

    def price(self, name: str) -> float:
        market = self.gateway.markets[name]
        if market.bids and market.asks:
            return (market.bids[0][0] + market.asks[0][0]) / 2
        return float(market.last or self.belief[name])

    def learn_from_trades(self, name: str, market, reversion: float) -> None:
        """Makers read the tape. Every share bought at the ask nudges their belief
        up, every share sold at the bid nudges it down; with no pressure, belief
        closes part of the gap back to true worth."""
        fresh = min(market.trade_count - self.seen_trades[name], len(market.trades))
        self.seen_trades[name] = market.trade_count
        traded = 0
        for trade in list(market.trades)[:fresh]:
            signed = trade["quantity"] if trade["side"] == "BUY" else -trade["quantity"]
            self.belief[name] *= 1 + signed * IMPACT
            traded += trade["quantity"]
        self.volume[name].append(traded)
        self.belief[name] += (self.worth[name] - self.belief[name]) * reversion

    def recent_move(self, name: str) -> float:
        """How far the price has moved over the last three seconds, as a fraction."""
        history = self.history[name]
        if len(history) < 10:
            return 0.0
        return abs(history[-1] - history[0]) / history[0]

    def order(self, account: int, name: str, side: str, quantity: int, price: int | None) -> None:
        market = self.gateway.markets[name]
        if price is not None:
            price = max(market.tick, round(price / market.tick) * market.tick)
        with contextlib.suppress(ValueError):
            self.gateway.submit_order(account, name, side, max(1, quantity), price)

    # ---- makers ----------------------------------------------------------------

    def requote(self, maker: int, name: str, market) -> None:
        for order in [o for o in self.gateway.orders.values()
                      if o["account"] == maker and o["symbol"] == name]:
            with contextlib.suppress(ValueError):
                self.gateway.cancel_order(order["id"], maker)

        # The faster the price is moving, the wider and smaller the quotes.
        caution = min(5.0, 1 + self.recent_move(name) * 60)
        fair = self.belief[name] * (1 + self.random.gauss(0, 0.0004))
        step = max(market.tick, fair * 0.001) * caution
        size = max(10, int(self.random.randint(150, 400) / caution))
        for level in range(4):
            self.order(maker, name, "BUY", size * (level + 1), math.floor(fair - step * (level + 0.7)))
            self.order(maker, name, "SELL", size * (level + 1), math.ceil(fair + step * (level + 0.7)))

    # ---- ordinary buyers and sellers ---------------------------------------------

    def ordinary_flow(self, name: str, market) -> None:
        if self.random.random() > 0.5:
            return
        price = self.price(name)
        account = self.random.choice(self.flow)

        # People give up on orders that have waited too long: keep the newest few.
        waiting = sorted(o["id"] for o in self.gateway.orders.values()
                         if o["account"] == account and o["symbol"] == name)
        for order_id in waiting[:-4]:
            with contextlib.suppress(ValueError):
                self.gateway.cancel_order(order_id, account)

        cheapness = (self.worth[name] - price) / self.worth[name]
        buys = self.random.random() < min(0.9, max(0.1, 0.5 + cheapness * 4))
        side = "BUY" if buys else "SELL"
        quantity = self.random.randint(10, 200)
        if self.random.random() < 0.6:
            self.order(account, name, side, quantity, None)                 # takes
        else:
            away = self.random.uniform(0, 0.003) * price
            self.order(account, name, side, quantity,
                       math.floor(price - away) if buys else math.ceil(price + away))   # waits

    # ---- scenarios -----------------------------------------------------------------

    def crash(self) -> None:
        """One seller, a fixed share of the volume, no regard for price."""
        if self.fund is None:
            return
        last_second = sum(self.volume[self.target])
        quantity = int(min(400, max(120, last_second * PARTICIPATION)))
        self.order(self.fund, self.target, "SELL", quantity, None)

    def squeeze(self, elapsed: float) -> None:
        """A crowd of buyers lifting the offer, harder as the price climbs."""
        for account in self.flow:
            if self.random.random() < 0.5:
                self.order(account, self.target, "BUY", int(60 + elapsed * 6), None)
