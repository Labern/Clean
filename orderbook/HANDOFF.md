# OrderBook(); handoff

Paste this into a new chat to carry on. Part 1 is all you need to use it. Part 2 is how it was built, for reference.

Start here: https://claude.ai/artifact/1xhhmkrPRtUmPE6YVcoaYU
Guide: https://claude.ai/artifact/8YozVS42w8fS4n7YghR5SH
Repository: https://github.com/Labern/Clean/tree/claude/exciting-archimedes-et5npr/orderbook

Owed: when I finish, a page I can show others: what it is, what I built, why it is impressive.

---

## Part 1: using it

### What it is

A stock exchange in C++23 that I (Labern) am writing by hand as a course. In order of priority: a lesson, an app, something to build on. A finished reference exists; I type my own version beside it, file by file, replacing the reference's comments with my own.

### Where things are

| Path | What |
|---|---|
| `orderbook/guide/index.html` | The guide. Read first. Open in a browser. |
| `orderbook/guide/OrderBook-Guide-Short.pdf` | The short guide, 31 pages: the lessons without the listings. |
| `orderbook/guide/OrderBook-Guide.pdf` | The full guide, 144 pages, every listing and note. |
| `orderbook/drills/index.html` | 20 short drills to read and type. |
| `orderbook/reference/` | The finished C++, a complete project: `CMakeLists.txt`, `include/orderbook/`, `src/`, `tests/`, `bench/`. Open in one VS Code window. |
| `orderbook/mine/` | My version: a folder I make from scratch, same shape, open in a second VS Code window. Not committed. |
| `orderbook/check.py` | Checks my version, file by file. |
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

code reference                        # VS Code window one: the finished code
mkdir -p mine/include/orderbook mine/src
code mine                             # VS Code window two: mine, from scratch
```

### The course

Order: **code, then the command line, then the web page.**

1. Read the guide's market section (bid, ask, spread, depth, volume, maker, taker).
2. Session 0: build the reference by hand with `clang++`, one command at a time.
3. Write 23 files in this order, in my own folder (`mine/include/orderbook/` for `.h`, `mine/src/` for `.cpp`):
   - **Session 1, the order book:** `types.h`, `order.h`, `price_level.h`, `price_level.cpp`, `command.h`, `event.h`, `order_book.h`, `order_book.cpp`
   - **Session 2, accounts and risk:** `balance.h`, `balance.cpp`, `account.h`, `account.cpp`, `exchange.h`, `exchange.cpp`
   - **Session 3, the command line:** `protocol.h`, `protocol.cpp`, `journal.h`, `journal.cpp`, `engine.h`, `engine.cpp`, `log.h`, `log.cpp`, `main.cpp`
4. After each file: `python3 check.py`. It compiles my file with warnings as errors, runs the reference tests against my code, and names the next file.
5. I send each file with my comments and questions. The assistant checks it against the reference and explains the design: the choice, the alternatives, what each costs.
6. Then I rebuild all 23 from memory (Exam mode in the guide hides the listings; `python3 check.py again` checks a folder called `again/`).
7. **Session 4, harden it:** five weaknesses were left in for me to fix (see below).
8. Then challenges: order pool, flat price ladder, a journal thread, strong types, more order types, circuit breakers, binary protocol, bots in C++, an interface other programs can call.

**Where I am now:** 0 of 23 files written.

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
cmake -S reference -B mine/build -G Ninja -DORDERBOOK_ENGINE_DIR=../mine && cmake --build mine/build
pip install -r platform/requirements.txt
python3 platform/gateway.py --engine mine/build/orderbook --history 6 --database postgresql://localhost/orderbook
```

Stocks: PEN, MIS, RAN, BIG against GBP. `--history 6` trades six weeks of simulated history through the engine first, each stock following a real episode (Nvidia May 2023, GameStop January 2021, the 2010 Flash Crash, SVB March 2023). Simple and full views; chart views from live to daily. Still to come when I ask: polish, users and logins, an interface for other programs.

---

## Part 2: how it was built (reference only)

- **Reference engine:** 23 files, 2,172 lines, 1,568 of code. Builds with every warning as an error on GCC 13 and on Clang 18 with libc++; all 78 tests pass, including under address and undefined-behaviour sanitizers. About 9.5 million operations a second in process, 2.5 million as text.
- **Tests:** Catch2, written to read as a specification. Storm tests audit the whole exchange after every order of a flash crash, a squeeze and a cancel storm. Replay test journals 5,000 random orders and rebuilds from the file.
- **Attacks:** `attacks/attack_engine.py` gives 11 held, 5 weak, 0 broken. `attacks/attack_gateway.py` is written but has not been run to completion.
- **Guide:** built by `python3 guide/build.py` from `guide/content.html`, `language.html`, `steps.py` and `notes.py`. Every listing and line count is read from the source, and the build fails if a note no longer matches the code. `node guide/pdf.js` renders the full PDF and `node guide/pdf.js --short` the short one.
- **Look:** white on true black, a white rule under headings, no shadows; green for bids, red for asks. Reading text is DM Sans; the brand face is used for the wordmark only. Code is shown as in VS Code with GitHub Dark, line numbers and coloured bracket pairs, and is highlighted everywhere it appears.
- **Lessons recorded:** `LESSONS.md` at the repository root, and `orderbook/docs/COURSE-TEMPLATE.md` for building another course this way.
