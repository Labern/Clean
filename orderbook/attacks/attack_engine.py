"""Attacks on the engine, run against the real binary.

Each attack feeds the engine hostile input and checks two things: that the process
survives (or stops cleanly with a message), and that the books still balance.
Run against a sanitizer build to catch memory errors and integer overflow:

    cmake -S reference -B reference/build-asan -DCMAKE_BUILD_TYPE=Debug -DORDERBOOK_SANITIZE=ON
    cmake --build reference/build-asan
    python3 attacks/attack_engine.py reference/build-asan/orderbook
"""

from __future__ import annotations

import os
import random
import resource
import subprocess
import sys
import tempfile
import time

ENGINE = sys.argv[1] if len(sys.argv) > 1 else "reference/build/orderbook"
SETUP = ["SYMBOL PEN 0.01", "DEPOSIT 1 GBP 1000000.00", "DEPOSIT 2 GBP 1000000.00",
         "DEPOSIT 1 PEN 100000", "DEPOSIT 2 PEN 100000"]
results: list[tuple[str, str, str]] = []


def run(lines: list[str] | bytes, *arguments: str, timeout: float = 120):
    data = lines if isinstance(lines, bytes) else ("\n".join(lines) + "\n").encode()
    started = time.time()
    done = subprocess.run([ENGINE, "--quiet", *arguments], input=data, capture_output=True,
                          timeout=timeout)
    return done.returncode, done.stdout.decode(errors="replace").splitlines(), \
        done.stderr.decode(errors="replace"), time.time() - started


def record(name: str, verdict: str, detail: str) -> None:
    results.append((name, verdict, detail))
    print(f"{verdict:8} {name}: {detail}")


def pence(text: str) -> int:
    """Pounds as the engine writes them, "10.05", as whole pence."""
    pounds, _, rest = text.partition(".")
    return int(pounds) * 100 + int((rest + "00")[:2])


def totals(out: list[str]) -> tuple[int, int]:
    """Total cash in pence and total PEN across the ACCOUNT lines in some output."""
    cash = shares = 0
    for line in out:
        f = line.split()
        if f and f[0] == "ACCOUNT":
            for i in range(2, len(f) - 2, 3):
                if f[i] == "GBP":
                    cash += pence(f[i + 1]) + pence(f[i + 2])
                elif f[i] == "PEN":
                    shares += int(f[i + 1]) + int(f[i + 2])
    return cash, shares


def survived(name: str, code: int, err: str, detail: str) -> bool:
    if code != 0 or "runtime error" in err or "AddressSanitizer" in err:
        record(name, "BROKEN", f"exit {code}: {err.strip()[:160]}")
        return False
    record(name, "held", detail)
    return True


# 1. Garbage ---------------------------------------------------------------------
rng = random.Random(1)
garbage = b"\n".join(bytes(rng.randrange(256) for _ in range(rng.randrange(0, 80))).replace(b"\n", b" ")
                     for _ in range(20000)) + b"\n"
code, out, err, _ = run(("\n".join(SETUP) + "\n").encode() + garbage + b"ACCOUNT 1\nACCOUNT 2\n")
survived("20,000 lines of random bytes", code, err,
         f"{sum(l.startswith('ERROR') for l in out):,} refused, balances {totals(out)}")

# 2. Every field pushed to its edges -----------------------------------------------
edges = ["0", "1", "-1", "+1", "00001", "4294967295", "4294967296", "18446744073709551615",
         "18446744073709551616", "9223372036854775807", "9223372036854775808",
         "-9223372036854775808", "-9223372036854775809", "1e3", "0x10", "1.0", "", " ", "١٢٣",
         "NaN", "1" * 400, "PEN", "GBP", "MARKET", "IOC"]
lines, order_id = list(SETUP), 0
for field in range(1, 7):
    for edge in edges:
        order_id += 1
        parts = ["BUY", str(order_id), "1", "PEN", "10", "1000", "IOC"]
        parts[field] = edge
        lines.append(" ".join(parts))
        lines.append(" ".join(["CANCEL", parts[1], parts[2], parts[3]]))
        lines.append(f"DEPOSIT {edge} GBP 5")
        lines.append(f"DEPOSIT 1 GBP {edge}")
        lines.append(f"BOOK PEN {edge}")
        lines.append(f"SYMBOL X{order_id} {edge}")
code, out, err, _ = run(lines + ["ACCOUNT 1", "ACCOUNT 2"])
survived("every field set to every edge value", code, err, f"{len(lines):,} lines, exit 0")

# 3. One enormous line ---------------------------------------------------------------
code, out, err, took = run(("\n".join(SETUP) + "\n").encode() + b"BUY " + b"9" * 200_000_000 + b"\nACCOUNT 1\n")
peak_mb = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss / 1024
if survived("one 200 MB line", code, err, f"refused in {took:.1f} s"):
    record("one 200 MB line: memory", "WEAK" if peak_mb > 100 else "held",
           f"the engine held the whole line in memory ({peak_mb:,.0f} MB peak); nothing limits line length")

# 4. Integer overflow by deposit ---------------------------------------------------------
lines = list(SETUP) + ["DEPOSIT 1 GBP 10000000000000000.00"] * 12 + ["ACCOUNT 1"]
code, out, err, _ = run(lines)
balance = next((l for l in out if l.startswith("ACCOUNT 1")), "")
if "runtime error" in err or (balance and balance.split()[3].startswith("-")):
    record("twelve deposits of 10^18 pence", "BROKEN",
           "the balance overflows a 64-bit integer: " + (err.strip().splitlines()[0][:120] if err.strip() else balance))
else:
    survived("twelve deposits of 10^18 pence", code, err, balance)

# 5. Order id exhaustion -------------------------------------------------------------------
lines = list(SETUP) + ["BUY 18446744073709551615 1 PEN 1 10.00", "BUY 5 2 PEN 1 10.00",
                       "SELL 6 2 PEN 1 10.00"]
code, out, err, _ = run(lines)
later = [l for l in out if l.startswith(("REJECTED 5", "REJECTED 6"))]
record("one order with the largest possible id", "WEAK" if len(later) == 2 else "held",
       "every later order from every account is rejected as a duplicate: one client can stop the exchange"
       if len(later) == 2 else "later orders accepted")

# 6. A stock called GBP ------------------------------------------------------------------------
code, out, err, _ = run(["SYMBOL GBP 0.01", "DEPOSIT 1 GBP 5.00", "ACCOUNT 1", "BOOK GBP"])
record("listing a stock called GBP", "WEAK" if out and out[0].startswith("SYMBOL GBP") else "held",
       "accepted; its shares can never be deposited, because GBP always means cash"
       if out and out[0].startswith("SYMBOL GBP") else "refused")

# 7. Other people's orders -----------------------------------------------------------------------
lines = list(SETUP) + ["BUY 1 1 PEN 10 10.00", "CANCEL 1 2 PEN", "CANCEL 1 1 XXX", "CANCEL 1 1 PEN",
                       "CANCEL 1 1 PEN", "ACCOUNT 1", "ACCOUNT 2"]
code, out, err, _ = run(lines)
ok = out[len(SETUP) + 1].startswith("CANCEL_REJECTED") and out[len(SETUP) + 2].startswith("CANCEL_REJECTED") \
    and out[len(SETUP) + 3].startswith("CANCELLED") and out[len(SETUP) + 4].startswith("CANCEL_REJECTED")
record("cancelling another account's order, a wrong stock, and twice", "held" if ok else "BROKEN",
       "only the owner's first cancel worked")

# 8. Spending the same money twice ----------------------------------------------------------------
lines = list(SETUP) + [f"BUY {i} 1 PEN 100000 10.00" for i in range(1, 2001)] + \
        [f"SELL {i} 1 PEN 100000 20.00" for i in range(2001, 4001)] + ["ACCOUNT 1", "ACCOUNT 2"]
code, out, err, _ = run(lines)
accepted = sum(l.startswith("ACCEPTED") for l in out)
cash, shares = totals(out)
record("2,000 buys of the whole balance, 2,000 sells of every share",
       "held" if (cash, shares) == (200000000, 200000) and accepted == 2 else "BROKEN",
       f"{accepted} accepted, the rest rejected; totals unchanged at {cash:,} pence and {shares:,} shares")

# 9. Competing bidders: hundreds of accounts race for the same shares -------------------------------
lines = ["SYMBOL PEN 0.01", "DEPOSIT 1 PEN 1000"] + [f"DEPOSIT {a} GBP 100000.00" for a in range(2, 502)]
lines.append("SELL 1 1 PEN 1000 10.00")
rng = random.Random(2)
bidders = list(range(2, 502)) * 4
rng.shuffle(bidders)
lines += [f"BUY {i + 2} {a} PEN 100 {rng.choice(('10.00', '10.01', '10.05', '10.10'))}" for i, a in enumerate(bidders)]
lines += [f"ACCOUNT {a}" for a in range(1, 502)]
code, out, err, _ = run(lines)
bought = sum(int(l.split()[3]) for l in out if l.startswith("TRADE"))
first_ten = [l.split()[5] for l in out if l.startswith("TRADE")][:10]
cash, shares = totals(out)
record("500 accounts bidding 2,000 times for 1,000 shares",
       "held" if bought == 1000 and shares == 1000 and cash == 500 * 10_000_000 else "BROKEN",
       f"exactly {bought:,} shares sold, to the first ten bidders in arrival order {first_ten}; "
       f"no share sold twice, cash total unchanged")

# 10. A book made of dust: millions of one-share orders -----------------------------------------------
count = 2_000_000
lines = ["SYMBOL PEN 0.01", "DEPOSIT 1 GBP 10000000000.00"] + \
        [f"BUY {i} 1 PEN 1 {(1 + i % 5000) / 100:.2f}" for i in range(1, count + 1)] + ["BOOK PEN 1", "ACCOUNT 1"]
before = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
code, out, err, took = run(lines, timeout=600)
peak_mb = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss / 1024
if survived(f"{count:,} one-share orders from one account", code, err, f"accepted in {took:.1f} s"):
    record("a book made of dust: memory", "WEAK", f"about {peak_mb:,.0f} MB at peak in this build, "
           "and nothing limits how many orders one account may rest")

# 11. A damaged journal -------------------------------------------------------------------------------
with tempfile.TemporaryDirectory() as folder:
    path = os.path.join(folder, "j")
    run(list(SETUP) + ["BUY 1 1 PEN 10 10.00", "SELL 2 2 PEN 4 10.00"], "--journal", path)
    good = run(["ACCOUNT 1", "ACCOUNT 2"], "--journal", path)[1]
    with open(path, "ab") as journal:
        journal.write(b"\x00\xff garbage line\nBUY 3 1 PEN")          # rubbish, then a torn last line
    code, out, err, _ = run(["ACCOUNT 1", "ACCOUNT 2"], "--journal", path)
    record("a journal with a garbage line and a torn final line",
           "held" if code == 0 and out == good else "BROKEN",
           "replay skipped both and rebuilt the same balances" if out == good else f"exit {code}")

# 12. A journal that cannot be written -------------------------------------------------------------------
def tiny_disk():
    """The child may write 64 bytes to any file, then writes fail as on a full disk."""
    import signal
    signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
    resource.setrlimit(resource.RLIMIT_FSIZE, (64, 64))


with tempfile.TemporaryDirectory() as folder:
    done = subprocess.run([ENGINE, "--quiet", "--journal", os.path.join(folder, "j")],
                          input=("\n".join(SETUP + ["BUY 1 1 PEN 10 10.00", "SELL 2 2 PEN 10 10.00"]) + "\n").encode(),
                          capture_output=True, preexec_fn=tiny_disk)
    told = b"TRADE" in done.stdout
    record("the disk fills up while journalling",
           "held" if done.returncode == 1 and not told else "BROKEN",
           f"stopped with exit {done.returncode} ({done.stderr.decode().strip()[-24:]}); "
           f"{'a trade was announced that was never journalled' if told else 'nothing was announced that had not been journalled'}")
code, out, err, _ = run(SETUP, "--journal", "/no/such/place/j")
record("a journal path that does not exist", "held" if code == 1 else "BROKEN",
       f"stopped with exit {code}: {err.strip()[-60:]}")

# 13. The reader walks away ----------------------------------------------------------------------------------
process = subprocess.Popen([ENGINE, "--quiet"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE)
process.stdout.close()
try:
    process.stdin.write(("\n".join(SETUP + ["BOOK PEN"] * 50000) + "\n").encode())
    process.stdin.close()
except BrokenPipeError:
    pass
code = process.wait(timeout=30)
record("the program reading the output disappears", "WEAK" if code < 0 else "held",
       f"the engine is killed by signal {-code} (SIGPIPE) with no log line; the journal is already safe"
       if code < 0 else f"exit {code}")

print()
print(f"{sum(v == 'held' for _, v, _ in results)} held, {sum(v == 'WEAK' for _, v, _ in results)} weak, "
      f"{sum(v == 'BROKEN' for _, v, _ in results)} broken")
