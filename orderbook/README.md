# OrderBook();

A stock exchange in C++23, written as a course: you type the engine yourself, file by file, and a checker runs
the finished code's tests against your version.

**Start with the guide:** open `guide/index.html`. On paper: `guide/OrderBook-Guide-Short.pdf` (31 pages) or
`guide/OrderBook-Guide.pdf` (144 pages, every listing).

## Two folders

```bash
code reference                         # VS Code window one: the finished code
mkdir -p mine/include/orderbook mine/src
code mine                              # VS Code window two: yours, from scratch
python3 check.py                       # checks mine/ and says what to write next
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
| `check.py` | Compiles and tests your engine, in writing order. |
| `guide/` | The guide (HTML and two PDFs), built from the source by `python3 guide/build.py`. |
| `drills/` | Twenty short C++ programs to read and type, with a page to type them in. |
| `attacks/` | Scripts that try to break the engine and the gateway. |
| `platform/` | The web side: gateway, PostgreSQL schema, trading page, market simulator. |
| `HANDOFF.md` | A summary to paste into a new chat. |
