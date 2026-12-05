# OrderBook();

A stock exchange in C++23, written as a course: you type the engine yourself, file by file, build file included,
and a checker runs the finished code's tests against your version.

**Start here:** https://labern.github.io/Clean/orderbook/ (the guide, the drills and both PDFs, on any device).
In this folder: open `guide/index.html`. On paper: `guide/OrderBook-Guide-Short.pdf` (@@SHORT@@ pages) or
`guide/OrderBook-Guide.pdf` (@@FULL@@ pages, every listing).

This is version 2. `CHANGELOG.md` says what changed from version 1 and how to get version 1 back.

## Two folders

```bash
code reference                               # VS Code window one: the finished code
mkdir -p mine/include/orderbook mine/src
cp -R reference/tests reference/bench mine/  # the tests and the benchmark, to read and to build against
cp reference/.clang-format mine/             # the layout rules
code mine                                    # VS Code window two: yours, from scratch
python3 check.py                             # checks mine/ and says what to write next
```

## The finished code

```bash
cmake -S reference -B reference/build -G Ninja && cmake --build reference/build
reference/build/orderbook_tests               # 78 tests
reference/build/orderbook_bench               # speed
reference/build/orderbook              # the exchange: type commands, Ctrl-D to stop
```

| Folder | What |
|---|---|
| `reference/` | The finished C++, a complete project: matching engine, accounts, text protocol, journal, tests. |
| `mine/` | Yours. You make it. Not committed. |
| `check.py` | Compiles and tests your engine, in writing order: the build file, then 23 files of C++. |
| `check_journey.py` | Walks the whole course in an empty folder and proves every stage builds and passes. |
| `guide/` | The guide (HTML and two PDFs), built from the source by `python3 guide/build.py`. |
| `drills/` | Twenty short C++ programs to read and type, with a page to type them in. |
| `attacks/` | Scripts that try to break the engine and the gateway. |
| `platform/` | The web side: gateway, PostgreSQL schema, trading page, market simulator. |
| `HANDOFF.md` | A summary to paste into a new chat. |
