"""History: a few weeks of trading, made before the exchange opens for the first time.

Nothing here is drawn or invented after the fact. Every candle on the chart comes
from real trades in the real engine: the simulator's traders are run on a
simulated clock, one beat per minute of each trading day, and the engine matches
their orders exactly as it would live.

What each stock is worth, day by day, follows a real episode (stories.json), scaled
to the stock's own starting price. The traders do the rest.
"""

from __future__ import annotations

import datetime
import json
import logging
import time
from pathlib import Path

log = logging.getLogger("history")

OPEN_HOUR, MINUTES = 8, 510          # 08:00 to 16:30, the London trading day


class History:
    def __init__(self, gateway):
        self.gateway = gateway
        self.stories = json.loads((Path(__file__).parent / "stories.json").read_text())

    async def build(self, weeks: int) -> None:
        gateway, simulator = self.gateway, self.gateway.simulator
        days = trading_days(weeks)
        started = time.time()
        step = 0

        for index, day in enumerate(days):
            opened = datetime.datetime.combine(day, datetime.time(OPEN_HOUR)).timestamp()
            for minute in range(MINUTES):
                now = opened + minute * 60
                gateway.clock = lambda now=now: now
                for name in gateway.markets:
                    simulator.worth[name] = self.worth(name, index, len(days), minute / MINUTES)
                    if minute == 0:
                        simulator.belief[name] = simulator.worth[name]   # overnight news is known at the open
                simulator.step(step, 0, history=True)
                step += 1
                await self.settle()
                if step % 20 == 0:
                    await gateway.store.flush()

        # Close: take the simulator's orders out, and leave the day's figures clean.
        for order in list(gateway.orders.values()):
            gateway.cancel_order(order["id"], order["account"])
        await self.settle()
        await gateway.store.flush()
        gateway.clock = time.time
        for market in gateway.markets.values():
            market.new_session()
        log.info("built %d trading days of history in %.0f s: %d commands",
                 len(days), time.time() - started, gateway.commands)

    def worth(self, name: str, day: int, days: int, through: float) -> float:
        """What the stock is worth at this moment: on the line from yesterday's close
        to today's, or along the day's own path if the story gives one."""
        story = self.stories[self.gateway.markets[name].name]
        start = next(s["start"] for s in self.gateway.config["symbols"] if s["name"] == name)
        closes = story["closes"]
        at = day - (days - len(closes))          # the story ends on the last day
        if at <= 0:
            return start * 1.0
        ratio = lambda i: closes[i] / closes[0]
        before, after = ratio(at - 1), ratio(at)

        intraday = story.get("intraday", {}).get(str(at))
        if intraday:
            # [[fraction of the day, price as a multiple of yesterday's close], ...]
            for (t0, m0), (t1, m1) in zip(intraday, intraday[1:]):
                if t0 <= through <= t1:
                    return start * before * (m0 + (m1 - m0) * (through - t0) / (t1 - t0))
        # A big overnight move shows up at the open; an ordinary day drifts.
        gap = 0.6 if abs(after / before - 1) > 0.08 else 0.0
        return start * (before + (after - before) * (gap + (1 - gap) * through))

    async def settle(self) -> None:
        """Send what is queued, ask for every book, and read until they all arrive:
        the simulator must see this beat's result before it acts on the next."""
        gateway = self.gateway
        for name in gateway.markets:
            gateway.send(f"BOOK {name} 14", journalled=False)
        await gateway.process.stdin.drain()
        waiting = len(gateway.markets)
        while waiting:
            line = (await gateway.process.stdout.readline()).decode().rstrip("\n")
            if line.startswith("BOOK "):
                waiting -= 1
            gateway.on_line(line)
        for market in gateway.markets.values():
            market.dirty = market.book_changed = False
        gateway.dirty_accounts.clear()
        gateway.new_trades.clear()
        gateway.notices.clear()


def trading_days(weeks: int) -> list[datetime.date]:
    """The last `weeks` x 5 weekdays before today, oldest first."""
    days, day = [], datetime.date.today()
    while len(days) < weeks * 5:
        day -= datetime.timedelta(days=1)
        if day.weekday() < 5:
            days.append(day)
    return days[::-1]
