"""Feeds two builds of the engine the same input and compares every byte they print.

    python3 attacks/compare_engines.py path/to/one/orderbook path/to/another/orderbook

Use it whenever the code is changed without meaning to change what it does: a
rename, a tidy-up, a faster container. It sends both programs the same 2.3 million
lines (busy trading sessions, random bytes, a stop and restart on a journal) and
fails at the first byte that differs. Version 2 of the engine was proved against
version 1 this way.
"""
import os, random, subprocess, sys, tempfile, hashlib
V1, V2 = sys.argv[1], sys.argv[2]

def run(binary, data, *args):
    done = subprocess.run([binary, "--quiet", *args], input=data, capture_output=True, timeout=600)
    return done.returncode, done.stdout

def session(seed, orders):
    rng = random.Random(seed)
    symbols = ["PEN", "MIS", "RAN", "BIG"]
    lines = ["SYMBOL PEN 0.01", "SYMBOL MIS 0.01", "SYMBOL RAN 0.01", "SYMBOL BIG 0.05", "SYMBOL PEN 0.01", "SYMBOL X 0"]
    for account in range(1, 41):
        lines.append(f"DEPOSIT {account} GBP {rng.randrange(1000, 500000)}.{rng.randrange(100):02}")
        for s in symbols:
            lines.append(f"DEPOSIT {account} {s} {rng.randrange(0, 20000)}")
    next_id, live = 1, []
    for _ in range(orders):
        roll = rng.random()
        account, symbol = rng.randrange(1, 43), rng.choice(symbols + ["NOPE"] * (rng.random() < 0.02))
        if roll < 0.62:
            side = rng.choice(["BUY", "SELL"])
            pence = rng.randrange(900, 1100) * (5 if symbol == "BIG" and rng.random() < 0.9 else 1)
            price = f"{pence // 100}.{pence % 100:02}"
            tail = " IOC" if rng.random() < 0.12 else ""
            order_id = next_id if rng.random() > 0.01 else rng.randrange(1, next_id + 1)
            next_id += 1
            lines.append(f"{side} {order_id} {account} {symbol} {rng.choice([1, 5, 10, 50, 100, 500, 0, 2500])} {price}{tail}")
            live.append((order_id, account, symbol))
        elif roll < 0.72:
            lines.append(f"{rng.choice(['BUY', 'SELL'])} {next_id} {account} {symbol} {rng.choice([1, 10, 100, 1000, 100000])} MARKET")
            next_id += 1
        elif roll < 0.92 and live:
            order_id, owner, sym = rng.choice(live)
            lines.append(f"CANCEL {order_id} {owner if rng.random() > 0.05 else account} {sym}")
        elif roll < 0.96:
            lines.append(f"BOOK {symbol} {rng.choice(['', '1', '5', '50'])}".rstrip())
        elif roll < 0.99:
            lines.append(f"ACCOUNT {account}")
        else:
            lines.append(rng.choice(["", "   ", "nonsense", "BUY", "BUY 1 2 3", "SELL x y z 1 1.00", "BUY 9 1 PEN 10 10.005",
                                     "BUY 9 1 PEN -5 10.00", "DEPOSIT 1 GBP -3", "BOOK", "ACCOUNT x", "CANCEL 1 1", "BUY 7 1 PEN 10 1e3",
                                     "DEPOSIT 1 GBP 99999999999999999999", "SYMBOL", "BUY 1 1 PEN 10 10.00 FOK", "buy 1 1 PEN 1 1.00"]))
    for s in symbols: lines.append(f"BOOK {s} 100")
    for account in range(1, 43): lines.append(f"ACCOUNT {account}")
    return ("\n".join(lines) + "\n").encode()

def garbage(seed, count):
    rng = random.Random(seed)
    return b"SYMBOL PEN 0.01\nDEPOSIT 1 GBP 1000.00\n" + b"\n".join(
        bytes(rng.randrange(256) for _ in range(rng.randrange(0, 90))).replace(b"\n", b" ") for _ in range(count)) + b"\nACCOUNT 1\nBOOK PEN\n"

total_lines = total_bytes = 0; ok = True
def compare(name, data, *args):
    global total_lines, total_bytes, ok
    a, b = run(V1, data, *args), run(V2, data, *args)
    same = a == b
    ok = ok and same
    total_lines += data.count(b"\n"); total_bytes += len(a[1])
    print(f"{'same  ' if same else 'DIFFER'} {name}: {data.count(b'\n'):,} lines in, {len(a[1]):,} bytes out, exit {a[0]}/{b[0]}, sha {hashlib.sha256(a[1]).hexdigest()[:12]} / {hashlib.sha256(b[1]).hexdigest()[:12]}")
    if not same:
        x, y = a[1].split(b"\n"), b[1].split(b"\n")
        for i, (p, q) in enumerate(zip(x, y)):
            if p != q: print("   first difference at line", i + 1, p[:120], "|", q[:120]); break
    return a, b

for seed in range(1, 9):
    compare(f"busy session, seed {seed}", session(seed, 150_000))
compare("one long session", session(99, 1_000_000))
for seed in range(1, 4):
    compare(f"random bytes, seed {seed}", garbage(seed, 50_000))

# stop and restart on a journal: the second run must carry on, and both journals must be the same bytes
with tempfile.TemporaryDirectory() as folder:
    data = session(7, 60_000); cut = data.rfind(b"\n", 0, len(data) // 2) + 1
    outs, journals = [], []
    for tag, binary in (("v1", V1), ("v2", V2)):
        journal = os.path.join(folder, tag + ".journal")
        first = run(binary, data[:cut], "--journal", journal); second = run(binary, data[cut:], "--journal", journal)
        outs.append((first, second)); journals.append(open(journal, "rb").read())
    same = outs[0] == outs[1] and journals[0] == journals[1]; ok = ok and same
    print(f"{'same  ' if same else 'DIFFER'} stop, restart and replay from the journal: journal {len(journals[0]):,} bytes, sha {hashlib.sha256(journals[0]).hexdigest()[:12]} / {hashlib.sha256(journals[1]).hexdigest()[:12]}")

print(f"\n{total_lines:,} command lines, {total_bytes:,} bytes of output compared.", "IDENTICAL" if ok else "NOT IDENTICAL")
sys.exit(0 if ok else 1)
