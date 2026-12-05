# OrderBook(); handoff

Paste this into a new chat to carry on. Part 1 is all you need to use it. Part 2 is how it was built, for reference.

Start here: https://labern.github.io/Clean/orderbook/
Guide: https://labern.github.io/Clean/orderbook/guide/
Short PDF: https://labern.github.io/Clean/orderbook/guide/OrderBook-Guide-Short.pdf
Repository: https://github.com/Labern/Clean/tree/claude/exciting-archimedes-et5npr/orderbook

This is version 2 (5 December 2026). `orderbook/CHANGELOG.md` lists what changed from version 1.

Owed: when I finish, a page I can show others: what it is, what I built, why it is impressive.

---

## Part 1: using it

### What it is

A stock exchange in C++23 that I (Labern) am writing by hand as a course. In order of priority: a lesson, an app, something to build on. A finished reference exists; I type my own version beside it, file by file, replacing the reference's comments with my own.

### Where things are

| Path | What |
|---|---|
| `orderbook/guide/index.html` | The guide. Read first. Open in a browser. |
| `orderbook/guide/OrderBook-Guide-Short.pdf` | The short guide, 50 pages: the lessons without the listings. |
| `orderbook/guide/OrderBook-Guide.pdf` | The full guide, 177 pages, every listing and note. |
| `orderbook/drills/index.html` | 20 short drills to read and type. |
| `orderbook/reference/` | The finished C++, a complete project: `CMakeLists.txt`, `include/orderbook/`, `src/`, `tests/`, `bench/`. Open in one VS Code window. |
| `orderbook/mine/` | My version: a folder I make from scratch, same shape, open in a second VS Code window. Not committed. |
| `orderbook/check.py` | Checks my version, file by file: the build file, then 23 files of C++. |
| `orderbook/check_journey.py` | Walks the whole course in an empty folder and proves every stage of it works. |
| `orderbook/attacks/` | Scripts that try to break the engine and the gateway. |
| `orderbook/platform/` | The web side: Python gateway, PostgreSQL schema, trading page, simulator. Parked until the C++ is done. |

### Setting up (Mac, Apple Clang 16 or newer)

```
xcode-select --install
brew install cmake ninja catch2 clang-format
cd orderbook
cmake -S reference -B reference/build -G Ninja && cmake --build reference/build
reference/build/orderbook_tests      # 78 tests
reference/build/orderbook_bench      # speed
reference/build/orderbook     # type commands; Ctrl-D to stop

python3 check.py reference            # the checker on the finished code: 24 of 24

code reference                        # VS Code window one: the finished code
mkdir -p mine/include/orderbook mine/src
cp -R reference/tests reference/bench mine/   # the tests and the benchmark, to read and to build against
cp reference/.clang-format mine/              # the layout rules
code mine                             # VS Code window two: mine, from scratch
```

### The course

Order: **code, then the command line, then the web page.**

1. Read the guide's market section (bid, ask, spread, depth, volume, maker, taker).
2. Session 0, eleven steps at the keyboard: build the reference by hand with `clang++`, look inside an object file, link it, cause an error at compile time, link time and run time, write a Makefile, drive CMake, start my own build file, use the debugger, and read the field guide to other people's projects.
3. Write 24 files in this order, in my own folder (`mine/CMakeLists.txt`, `mine/include/orderbook/` for `.h`, `mine/src/` for `.cpp`):
   - **Session 0, the build file:** `CMakeLists.txt`. I write its top in Session 0 and add a line each time a source file is finished; the guide has the schedule, and the checker says when it has fallen out of step.
   - **Session 1, the order book:** `types.h`, `order.h`, `price_level.h`, `price_level.cpp`, `command.h`, `event.h`, `order_book.h`, `order_book.cpp`
   - **Session 2, accounts and risk:** `balance.h`, `balance.cpp`, `account.h`, `account.cpp`, `exchange.h`, `exchange.cpp`
   - **Session 3, the command line:** `protocol.h`, `protocol.cpp`, `journal.h`, `journal.cpp`, `engine.h`, `engine.cpp`, `log.h`, `log.cpp`, `main.cpp`
4. After each file: add it to my build file if it is a source file, `cmake --build build` inside `mine`, then `python3 check.py`. The checker compiles my file with warnings as errors, runs the reference tests against my code, checks my build file is in step, and names the next file. At the end it builds everything with my own build file.
5. I send each file with my comments and questions. The assistant checks it against the reference and explains the design: the choice, the alternatives, what each costs.
6. Then I rebuild all 24 from memory (Exam mode in the guide hides the listings; `python3 check.py again` checks a folder called `again/`).
7. **Session 4, harden it:** five weaknesses were left in for me to fix (see below).
8. Then challenges: order pool, flat price ladder, a journal thread, strong types, more order types, circuit breakers, binary protocol, bots in C++, an interface other programs can call.

**Where I am now:** 0 of 24 files written.

### How the assistant should work with me

- My C++ knowledge is the priority, above the app and above the web side.
- Explain in plain English, technical where the subject is technical, no acronyms, short paragraphs.
- For every design point: what was chosen, what the alternatives were, what each costs. Struct or class and why; each integer type and why; each container and why.
- The code must read as professional, human-written C++: clean, clear, commented properly. General principles over the latest tricks.
- **Add no code to the reference engine without my permission**, and say why when asking.
- Use real market terms and explain them.
- Do not do the typing for me. Check what I send.

### The engine in one page

- Four layers, each knowing only the ones below: `PriceLevel` (queue at one price, a hand-written doubly linked list through the orders) → `OrderBook` (one stock: `std::map` of levels per side, `std::unordered_map` owning the orders) → `Exchange` (all books, all accounts; validate, reserve, settle) → `Engine` (text in, text out, journal).
- Money is pounds sterling. People read and write pounds everywhere, the command line included (`BUY 1 1 PEN 100 10.05`);
  inside, the engine holds whole pence in `std::int64_t` (1005). One `Currency` constant names GBP and its two decimals,
  so another currency starts with one change. `protocol.cpp` is the only place pounds and pence meet. Quantity is `std::uint32_t`. `Order` is 56 bytes.
- Matching is price-time priority. Trades happen at the maker's price. Limit, market, immediate-or-cancel, cancel, self-trade prevention.
- Money is reserved before an order touches the book and released or spent after. The books balance to the penny after every command, and a test audits that.
- Errors: `std::expected` for rejections, exceptions for the journal failing, `assert` for our own bugs.
- One thread, no clock: the same commands always give the same events, so replaying the journal rebuilds the exchange exactly.

### The command line

```
SYMBOL  <name> <tick>                    e.g. SYMBOL PEN 0.01
DEPOSIT <account> <GBP | symbol> <amount>    e.g. DEPOSIT 1 GBP 10000.00, DEPOSIT 2 PEN 500
BUY     <order_id> <account> <symbol> <quantity> <price | MARKET> [IOC]    e.g. BUY 7 1 PEN 100 10.05
SELL    <order_id> <account> <symbol> <quantity> <price | MARKET> [IOC]
CANCEL  <order_id> <account> <symbol>
BOOK    <symbol> [depth]
ACCOUNT <account>
```

Each line is a row of fields whose meaning is their position: `BUY 7 1 PEN 100 10.05` is order id 7, account 1, stock PEN, 100 shares, £10.05. At a terminal the engine answers in bold and colour with a line under each answer saying what it means; through a pipe it prints the bare lines. `orderbook --help` lists the fields.

Events out: `ACCEPTED`, `REJECTED`, `TRADE`, `CANCELLED`, `BOOK`, `ACCOUNT`, `ERROR`. Order ids must go up. `reference/build/orderbook --journal file` remembers everything and replays it on the next start.

### Session 4: the weaknesses left for me

1. A line can be any length (memory).
2. One order with the largest possible id blocks every later order.
3. A stock can be named `GBP`.
4. No limit on resting orders per account (memory).
5. The engine dies silently if the program reading its output goes away.

One real bug was found and fixed with my permission: repeated huge deposits overflowed a 64-bit balance. A supply cap (`max_supply`) now prevents it.

### The web side (parked)

It runs, and uses whatever engine binary it is pointed at, so my own build becomes the real backend:

```
cmake -S mine -B mine/build -G Ninja && cmake --build mine/build     # my own build file
pip install -r platform/requirements.txt
python3 platform/gateway.py --engine mine/build/orderbook --history 6 --database postgresql://localhost/orderbook
```

The page trades as Lemon (account 1) or Sol (account 2). Stocks: PEN, MIS, RAN, BIG against GBP. `--history 6` trades six weeks of simulated history through the engine first, each stock following a real episode (Nvidia May 2023, GameStop January 2021, the 2010 Flash Crash, SVB March 2023). Simple and full views; chart views from live to daily. Still to come when I ask: polish, users and logins, an interface for other programs.

---

## Part 2: how it was built (reference only)

- **Reference engine:** 23 files of C++, 2,313 lines, 1,652 of code, and a 77-line build file. Builds with every warning as an error on GCC 13 and on Clang 18 with libc++; all 78 tests pass, including under address and undefined-behaviour sanitizers. Measured at 6.5 to 9.5 million operations a second in process and 1.2 to 2.5 million as text, on a shared cloud machine on a busy and a quiet day; the figure moves with the machine.
- **Version 2 against version 1:** `attacks/compare_engines.py` fed both engines the same 2,352,280 command lines; all 153 MB of output matched byte for byte, a stop and replay from the journal included. The one intended difference: a 65,536th stock is now refused as `TOO_MANY_SYMBOLS`.
- **The course itself is tested:** `check_journey.py` starts from an empty folder, adds the files in writing order, grows the build file by the guide's schedule, and checks that every stage builds, passes its tests and passes the checker.
- **Tests:** Catch2, written to read as a specification. Storm tests audit the whole exchange after every order of a flash crash, a squeeze and a cancel storm. Replay test journals 5,000 random orders and rebuilds from the file.
- **Attacks:** `attacks/attack_engine.py` gives 11 held, 5 weak, 0 broken. `attacks/attack_gateway.py` is written but has not been run to completion.
- **Guide:** built by `python3 guide/build.py` from `guide/content.html`, `language.html`, `steps.py` and `notes.py`. Every listing and line count is read from the source, and the build fails if a note no longer matches the code. `node guide/pdf.js` renders the full PDF and `node guide/pdf.js --short` the short one.
- **Look:** white on true black, a white rule under headings, no shadows; green for bids, red for asks. Reading text is DM Sans; the brand face is used for the wordmark only. Code is shown as in VS Code with GitHub Dark, line numbers and coloured bracket pairs, and is highlighted everywhere it appears.
- **Lessons recorded:** `LESSONS.md` at the repository root, and `orderbook/docs/COURSE-TEMPLATE.md` for building another course this way.
