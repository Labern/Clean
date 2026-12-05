"""Proves the database's event log is enough to rebuild the exchange.

Reads every command from PostgreSQL in the order it was recorded, feeds it to a
brand new engine with no journal, and compares the result with the live exchange:
every balance of every account, and every book. Stop the simulator first, so the
live exchange is standing still while it is compared.

    python verify_replay.py --database postgresql://localhost/orderbook
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
import urllib.request
from pathlib import Path

import psycopg

from gateway import from_wire

HERE = Path(__file__).parent


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--database", required=True)
    parser.add_argument("--engine", default=str(HERE.parent / "reference" / "build" / "orderbook"))
    parser.add_argument("--journal", default=str(HERE / "data" / "orderbook.journal"))
    parser.add_argument("--gateway", default="http://127.0.0.1:8000")
    arguments = parser.parse_args()

    with psycopg.connect(arguments.database) as connection:
        commands = [row[0] for row in connection.execute(
            "select line from events where direction = 'IN' order by seq")]
    print(f"{len(commands):,} commands in the database's event log")

    journal = Path(arguments.journal).read_text().splitlines()
    same_as_journal = commands == journal
    print(f"{len(journal):,} commands in the engine's journal: "
          f"{'identical' if same_as_journal else 'DIFFERENT'}")

    live = json.load(urllib.request.urlopen(arguments.gateway + "/api/state"))
    queries = [f"BOOK {name} 14" for name in live["markets"]]
    queries += [f"ACCOUNT {account['id']}" for account in live["accounts"]]

    rebuilt = subprocess.run([arguments.engine, "--quiet"], input="\n".join(commands + queries) + "\n",
                             capture_output=True, text=True, check=True).stdout.splitlines()
    answers = rebuilt[-len(queries):]

    mismatches = 0
    for answer in answers:
        fields = answer.split(" ")
        if fields[0] == "BOOK":
            market = live["markets"][fields[1]]
            asks_at = fields.index("ASKS")
            bids = [[from_wire(p), int(v)] for p, v in (f.split("x") for f in fields[7:asks_at])]
            asks = [[from_wire(p), int(v)] for p, v in (f.split("x") for f in fields[asks_at + 1:])]
            if bids != market["bids"] or asks != market["asks"]:
                mismatches += 1
                print(f"  book {fields[1]} differs")
        elif fields[0] == "ACCOUNT":
            account = next(a for a in live["accounts"] if a["id"] == int(fields[1]))
            balances = {fields[i]: [(from_wire if fields[i] == "GBP" else int)(fields[i + 1]),
                                    (from_wire if fields[i] == "GBP" else int)(fields[i + 2])]
                        for i in range(2, len(fields) - 2, 3)}
            if balances != account["balances"]:
                mismatches += 1
                print(f"  account {fields[1]} differs")

    print(f"{len(live['markets'])} books and {len(live['accounts'])} accounts compared: "
          f"{'all identical' if mismatches == 0 else f'{mismatches} DIFFERENT'}")
    return 0 if same_as_journal and mismatches == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
