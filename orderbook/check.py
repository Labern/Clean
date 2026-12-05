#!/usr/bin/env python3
"""Checks your hand-written engine, file by file, in the order you write it.

    python3 check.py              checks your engine in mine/
    python3 check.py reference    checks the finished one, to see what "done" looks like
    python3 check.py again        checks a folder called again/ (the rebuild from memory)
    python3 check.py -v           also prints every compiler command it runs

Your folder has the same shape as reference/: include/ob/ for headers, src/ for
source files, the same file names. You make the folders and the files; this script
never writes inside your folder. For each file, in order, it:

  1. compiles it on its own, with every warning switched on and treated as an error;
  2. once enough files exist to test something, builds the reference tests against
     YOUR code and runs them;
  3. at the end, links the program and drives it from the command line.

It stops at the first file that is missing or broken and tells you what to do next.
Nothing here uses CMake: the commands are the same ones Session 0 has you type by
hand, so with -v you can read exactly what is being compiled and linked.
"""

from __future__ import annotations

import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
TESTS = ROOT / "reference" / "tests"
VERBOSE = "-v" in sys.argv
WORK = ROOT / next((a for a in sys.argv[1:] if not a.startswith("-")), "mine")
OUT = ROOT / ".check" / WORK.name      # compiler output is kept out of your folder

CXX = os.environ.get("CXX") or ("clang++" if platform.system() == "Darwin" else "g++")
WARNINGS = ["-Wall", "-Wextra", "-Wpedantic", "-Wconversion", "-Wsign-conversion", "-Wshadow",
            "-Wnon-virtual-dtor", "-Wold-style-cast", "-Wcast-align", "-Woverloaded-virtual", "-Werror"]
FLAGS = ["-std=c++23", "-O1", "-g", *WARNINGS, f"-I{WORK / 'include'}", f"-I{TESTS}"]

# The order to write the files in. Each one needs only the files above it.
# (file, what to say about it, tests that can run once it compiles: {test: sources it links})
STEPS = [
    ("Session 1 · the order book", None, None),
    ("include/ob/types.h", "the vocabulary: every integer type and enum", None),
    ("include/ob/order.h", "one resting order, 56 bytes", None),
    ("include/ob/price_level.h", "the queue at one price", None),
    ("src/price_level.cpp", "the linked list", {"price_level": ["price_level"]}),
    ("include/ob/command.h", "what the outside world can ask", None),
    ("include/ob/event.h", "what the exchange reports back", None),
    ("include/ob/order_book.h", "three containers and their jobs", None),
    ("src/order_book.cpp", "matching", {"order_book": ["price_level", "order_book"]}),
    ("Session 2 · accounts and risk", None, None),
    ("include/ob/balance.h", "available and reserved", None),
    ("src/balance.cpp", "the four ways money moves", {"balance": ["balance"]}),
    ("include/ob/account.h", "cash and holdings", None),
    ("src/account.cpp", "a holding on demand", {"account": ["balance", "account"]}),
    ("include/ob/exchange.h", "check, reserve, settle", None),
    ("src/exchange.cpp", "the rules about money",
     {"exchange": ["price_level", "order_book", "balance", "account", "exchange"],
      "storm": ["price_level", "order_book", "balance", "account", "exchange"]}),
    ("Session 3 · the command line", None, None),
    ("include/ob/protocol.h", "the wire format", None),
    ("src/protocol.cpp", "text to commands, events to text",
     {"protocol": ["price_level", "order_book", "balance", "account", "exchange", "protocol"]}),
    ("include/ob/journal.h", "the exchange's memory", None),
    ("src/journal.cpp", "append, flush, fail loudly", None),
    ("include/ob/engine.h", "text in, text out", None),
    ("src/engine.cpp", "parse, journal, apply",
     {"engine": ["price_level", "order_book", "balance", "account", "exchange", "protocol", "journal", "engine"],
      "replay": ["price_level", "order_book", "balance", "account", "exchange", "protocol", "journal", "engine"]}),
    ("include/ob/log.h", "one line to standard error", None),
    ("src/log.cpp", "levels and a timestamp", None),
    ("src/main.cpp", "options, signals, the read loop", "program"),
]
PARTS = ["price_level", "order_book", "balance", "account", "exchange", "protocol", "journal", "engine", "log"]

COLOUR = sys.stdout.isatty()
def paint(code: str, text: str) -> str:
    return f"\033[{code}m{text}\033[0m" if COLOUR else text
OK, BAD, DIM, BOLD = (lambda t: paint("32", t)), (lambda t: paint("31", t)), (lambda t: paint("2", t)), (lambda t: paint("1", t))


def run(command: list[str], **options) -> subprocess.CompletedProcess:
    if VERBOSE:
        print(DIM("    $ " + " ".join(str(c) for c in command)))
    return subprocess.run([str(c) for c in command], capture_output=True, text=True, **options)


def catch2() -> list[str]:
    """Where Catch2 lives: ask pkg-config, then Homebrew, then the usual install folders, then the default paths."""
    if shutil.which("pkg-config"):
        found = run(["pkg-config", "--cflags", "--libs", "catch2-with-main"])
        if found.returncode == 0:
            return found.stdout.split()
    if shutil.which("brew"):
        prefix = run(["brew", "--prefix", "catch2"]).stdout.strip()
        if prefix and Path(prefix, "include").exists():
            return [f"-I{prefix}/include", f"-L{prefix}/lib", "-lCatch2Main", "-lCatch2"]
    # A copy built from source and installed by hand: the same places CMake searches.
    for prefix in (Path.home() / ".local", Path("/usr/local"), Path("/opt/homebrew")):
        if (prefix / "include" / "catch2").is_dir():
            return [f"-I{prefix}/include", f"-L{prefix}/lib", "-lCatch2Main", "-lCatch2"]
    return ["-lCatch2Main", "-lCatch2"]


def stale(target: Path, *sources: Path) -> bool:
    """Rebuild if the target is older than its source or than any of your headers."""
    if not target.exists():
        return True
    headers = list((WORK / "include" / "ob").glob("*.h")) + [TESTS / "support.h", Path(__file__)]
    return any(s.stat().st_mtime > target.stat().st_mtime for s in [*sources, *headers] if s.exists())


def first_errors(text: str, limit: int = 14) -> str:
    lines = [line for line in text.splitlines() if line.strip()]
    shown = lines[:limit] + ([DIM(f"... and {len(lines) - limit} more lines")] if len(lines) > limit else [])
    return "\n".join("      " + line.replace(str(ROOT) + "/", "") for line in shown)


def compile_file(file: Path) -> str | None:
    """Compiles one of your files. Returns the compiler's complaint, or None."""
    if file.suffix == ".h":
        # A header is checked by compiling a file that includes it and nothing else:
        # it must stand on its own, without relying on what some other file included.
        probe = OUT / (file.stem + "_alone.cpp")
        probe.write_text(f'#include "ob/{file.name}"\n')
        marker = OUT / (file.name + ".ok")
        if not stale(marker, file):
            return None
        done = run([CXX, *FLAGS, "-fsyntax-only", probe])
        if done.returncode == 0:
            marker.touch()
            return None
        return done.stderr
    target = OUT / (file.stem + ".o")
    if not stale(target, file):
        return None
    done = run([CXX, *FLAGS, "-c", file, "-o", target])
    return None if done.returncode == 0 else done.stderr


def run_test(name: str, parts: list[str], library: list[str]) -> tuple[int, int, str]:
    """Builds one reference test file against your objects and runs it.
    Returns (tests passed, tests in the file, what went wrong)."""
    source, target = TESTS / f"test_{name}.cpp", OUT / f"test_{name}"
    objects = [OUT / f"{part}.o" for part in parts]
    if stale(target, source, *objects):
        include = [flag for flag in library if flag.startswith("-I")]
        done = run([CXX, *FLAGS, *include, source, *objects, "-o", target,
                    *[flag for flag in library if not flag.startswith("-I")]])
        if done.returncode != 0:
            hint = ""
            if "catch2" in done.stderr.lower() and "No such file" in done.stderr or "file not found" in done.stderr:
                hint = "\n      Catch2 is not installed: brew install catch2"
            return 0, 0, "the test would not build against your code:\n" + first_errors(done.stderr) + hint
    try:
        done = run([target], timeout=120)
    except subprocess.TimeoutExpired:
        return 0, 0, "the test ran for two minutes without finishing: look for a loop that never ends"
    text = done.stdout + done.stderr
    passed = re.search(r"All tests passed \(\d+ assertions? in (\d+) test cases?\)", text)
    if passed:
        return int(passed.group(1)), int(passed.group(1)), ""
    counts = re.search(r"test cases:\s*(\d+)\s*\|(?:\s*(\d+) passed\s*\|)?\s*(\d+) failed", text)
    names = re.findall(r"^-{79}\n(.+)\n-{79}\n", text, re.M)
    failures = text.split("." * 79)
    detail = failures[1].strip().splitlines()[:9] if len(failures) > 1 else text.strip().splitlines()[-9:]
    problem = "failing: " + "; ".join(dict.fromkeys(names)) + "\n" + first_errors("\n".join(detail))
    if done.returncode < 0:
        problem = f"the test crashed (signal {-done.returncode}): an assert fired or memory was misused\n" + \
                  first_errors("\n".join(text.strip().splitlines()[-9:]))
    if counts:
        return int(counts.group(2) or 0), int(counts.group(1)), problem
    return 0, 0, problem


SESSION = ["SYMBOL PEN 0.01", "DEPOSIT 1 GBP 10000.00", "DEPOSIT 2 PEN 500", "SELL 1 2 PEN 100 10.00",
           "SELL 2 2 PEN 100 10.10", "BUY 3 1 PEN 150 10.10", "BUY 4 1 PEN 100 9.90", "BOOK PEN",
           "CANCEL 4 1 PEN", "ACCOUNT 1", "ACCOUNT 2", "nonsense"]
EXPECTED = ["SYMBOL PEN 0.01", "DEPOSITED 1 GBP 10000.00", "DEPOSITED 2 PEN 500",
            "ACCEPTED 1 2 PEN SELL 100 10.00", "ACCEPTED 2 2 PEN SELL 100 10.10",
            "ACCEPTED 3 1 PEN BUY 150 10.10", "TRADE PEN 10.00 100 1 3 2 1 BUY", "TRADE PEN 10.10 50 2 3 2 1 BUY",
            "ACCEPTED 4 1 PEN BUY 100 9.90", "BOOK PEN LAST 10.10 VOLUME 150 BIDS 9.90x100 ASKS 10.10x50",
            "CANCELLED 4 1 PEN 100 REQUESTED", "ACCOUNT 1 GBP 8495.00 0.00 PEN 150 0",
            "ACCOUNT 2 GBP 1505.00 0.00 PEN 300 50", "ERROR UNKNOWN_COMMAND nonsense"]


def check_program() -> tuple[int, int, str]:
    """Links your program and uses it the way a person at a terminal would."""
    program = OUT / "orderbook"
    objects = [OUT / f"{part}.o" for part in [*PARTS, "main"]]
    if stale(program, *objects):
        done = run([CXX, *objects, "-o", program])
        if done.returncode != 0:
            return 0, 4, "the program would not link:\n" + first_errors(done.stderr)

    def session(lines: list[str], *arguments: str) -> subprocess.CompletedProcess:
        return run([program, "--quiet", *arguments], input="\n".join(lines) + "\n", timeout=20)

    passed, problems = 0, []
    done = session(SESSION)
    if done.returncode == 0 and done.stdout.splitlines() == EXPECTED:
        passed += 1
    else:
        got = done.stdout.splitlines()
        wrong = next((i for i, line in enumerate(EXPECTED) if i >= len(got) or got[i] != line), len(EXPECTED))
        problems.append(f"a short session: line {wrong + 1} should be\n        {EXPECTED[min(wrong, len(EXPECTED) - 1)]}\n"
                        f"      but your program printed\n        {got[wrong] if wrong < len(got) else '(nothing)'}")

    with tempfile.TemporaryDirectory() as folder:
        journal = str(Path(folder) / "journal")
        session(SESSION[:7], "--journal", journal)
        again = session(SESSION[7:], "--journal", journal)
        if again.returncode == 0 and again.stdout.splitlines() == EXPECTED[9:]:
            passed += 1
        else:
            problems.append("stop and restart with --journal: the second run should carry on where the first stopped")

    if session([], "--no-such-option").returncode == 1:
        passed += 1
    else:
        problems.append("an unknown option should print an error and exit with code 1")
    if session([]).returncode == 0:
        passed += 1
    else:
        problems.append("end of input should be a clean exit with code 0")
    return passed, 4, "\n      ".join(problems)


def lines_in(file: Path) -> int:
    return sum(1 for _ in file.open())


def main() -> int:
    work = WORK.relative_to(ROOT)
    for folder in (WORK, WORK / "include" / "ob", WORK / "src"):
        if not folder.is_dir():
            print(f"There is no {folder.relative_to(ROOT)}/ yet. Make it:\n\n    mkdir -p {folder.relative_to(ROOT)}\n")
            return 1
    OUT.mkdir(parents=True, exist_ok=True)
    library = catch2()
    formatter = shutil.which("clang-format")

    rows, stopped, next_file = [], None, None
    files_done = tests_passed = tests_total = 0
    for file, about, tests in STEPS:
        if about is None:
            rows.append(("heading", file, ""))
            continue
        path = WORK / file
        name = Path(file).name
        if stopped:
            rows.append(("todo", name, about))
            continue
        if not path.exists():
            stopped, next_file = "missing", file
            rows.append(("next", name, about))
            continue

        problem = compile_file(path)
        if problem:
            stopped, next_file = "broken", file
            rows.append(("bad", name, "does not compile\n" + first_errors(problem)))
            continue

        note = f"{lines_in(path)} lines"
        if formatter and run([formatter, "--dry-run", "--Werror", f"--style=file:{ROOT / 'reference' / '.clang-format'}", path]).returncode != 0:
            note += DIM(f" · layout differs: clang-format -i {path.relative_to(ROOT)}")
        failed = ""
        if tests == "program":
            passed, total, failed = check_program()
            tests_passed, tests_total = tests_passed + passed, tests_total + total
            note = f"{passed} of {total} command-line checks pass · " + note
        elif tests:
            for test, parts in tests.items():
                passed, total, problem = run_test(test, parts, library)
                tests_passed, tests_total = tests_passed + passed, tests_total + total
                note = (f"{passed} of {total} tests pass" if total else "tests did not run") + f" (test_{test}.cpp) · " + note
                failed = failed or problem
        if failed:
            stopped, next_file = "failing", file
            rows.append(("bad", name, note + "\n      " + failed))
        else:
            files_done += 1
            rows.append(("ok", name, note))

    total_files = sum(1 for _, about, _ in STEPS if about is not None)
    bar = "▰" * files_done + "▱" * (total_files - files_done)
    print(BOLD("OrderBook();") + f"  {files_done} of {total_files} files  {bar}  {tests_passed} checks passing"
          + DIM(f"   [{WORK.relative_to(ROOT)}/ with {CXX}]"))
    for kind, name, text in rows:
        if kind == "heading":
            print("\n" + BOLD(name))
        elif kind == "ok":
            print(f"  {OK('✓')} {name:18} {text}")
        elif kind == "bad":
            print(f"  {BAD('✗')} {name:18} {text}")
        elif kind == "next":
            print(f"  {BOLD('→')} {BOLD(f'{name:18}')} write this next: {text}")
        else:
            print(DIM(f"  · {name:18} {text}"))

    print()
    if not stopped:
        print(OK("All of it works.") + " Build it with CMake, and it is the exchange the web page runs:")
        print(f"  cmake -S reference -B {work}/build -G Ninja -DOB_ENGINE_DIR=../{work} && cmake --build {work}/build")
        return 0
    where = f"{WORK.relative_to(ROOT)}/{next_file}"
    print({"missing": f"Next: write {where}", "broken": f"Fix {where} so it compiles, then run this again.",
           "failing": f"{where} compiles but does not behave yet. Read the first failure above."}[stopped])
    return 1


if __name__ == "__main__":
    sys.exit(main())
