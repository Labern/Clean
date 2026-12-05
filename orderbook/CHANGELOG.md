# OrderBook(); versions

## Version 2 · 5 December 2026

The engine does exactly what version 1 did. What changed is what things are called, and how much of the toolchain
the course teaches.

**Names**
- `ob` is `orderbook` everywhere: the folder `include/orderbook/`, the namespace, `#include "orderbook/order.h"`,
  and the build's names (`orderbook_engine`, `orderbook_tests`, `orderbook_bench`, `ORDERBOOK_SANITIZE`).
- In `protocol.cpp`, `f` is `fields` and `f.field[2]` is `fields.word[2]`; `ioc` is `immediate_or_cancel`.
- `Exchange::check` is `Exchange::validate`. `log` is `write_log`.
- Listing a 65,536th stock is refused as `TooManySymbols` (`TOO_MANY_SYMBOLS`). Version 1 called it `UnknownSymbol`,
  which was wrong. A hidden test proves it: `orderbook_tests "[.slow]"`.
- The two people in tests, examples and on the trading page are Lemon (account 1) and Sol (account 2).
- Comments above `#pragma once` and the first `#include` lines say what they are for, with the `#ifndef` form shown.

**The build file is yours to write**
- `CMakeLists.txt` is the first of 24 files. Its top is written in Session 0 and it gains a line with each source
  file. The same text builds any folder of this shape, so yours is the reference's.
- `check.py` reads your build file on every run, says when it has fallen out of step, and at the end builds the whole
  project with it.

**Session 0 teaches the whole toolchain**, in eleven steps at the keyboard: the tools and what each is for; the
preprocessor and every line that starts with `#`; compiling one file and reading its flags; linking, and static and
dynamic libraries; the three moments an error can happen (compile, link, run) and where `const` and `constexpr` come
in; writing a Makefile; driving CMake; starting your build file; the debugger; layout; and a field guide to building
and reading a project you have just cloned.

**A command line a person can read**
- At a terminal the engine answers in bold and colour (green done, red refused, yellow left the book, cyan a
  trade), with a dimmed line under each answer saying what it means and what each field is. Through a pipe it prints
  the same bare lines as before, byte for byte: programs read those. `check.py` tests both.
- The guide explains every line of every session at the moment you type it, takes `BUY 1 1 PEN 10 10.00` apart field
  by field, and says why the format is positional. A command line made of words is a challenge card.

**Fixed**
- The course would have stopped its learner at file 8: the order book's tests included a header from Session 2.
  The audit now lives in `tests/audit.h`. `check_journey.py` walks the whole course from an empty folder and proves
  every stage of it builds, tests and passes.
- Found by an independent read of every file: the benchmark called price levels "orders resting" and counted
  cancels as trades; four comments said something the code does not do; a dozen files used a standard header they
  did not include. All corrected.
- The guide's walkthrough (notes beside the code, lines lighting up) now stays side by side on an iPad, and narrow
  screens get the navigation as a bar across the top.

**Proof that nothing else changed**
- `attacks/compare_engines.py` fed the version 1 and version 2 engines the same 2,352,280 command lines. All
  153 MB of output matched byte for byte, a stop and replay from the journal included.
- 78 tests and 117,476 assertions pass, also under the memory and arithmetic checkers. The attack report is
  unchanged: 11 held, 5 weak, 0 broken.

## Version 1 · 5 December 2026

The first complete course: commit `98a0b27` on branch `claude/exciting-archimedes-et5npr`.

```
git worktree add ../orderbook-v1 98a0b27      # version 1, in a folder beside this one, to look at
git tag orderbook-v1 98a0b27 && git push origin orderbook-v1     # to name it on GitHub
```
