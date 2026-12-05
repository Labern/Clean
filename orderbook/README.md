# OrderBook();

A stock exchange in C++23, written as a course: you type the engine yourself, file by file, and a checker runs
the reference tests against your version.

**Start with the guide:** open `guide/index.html`, or read `guide/OrderBook-Guide.pdf`.

```
cmake -S . -B build -G Ninja && cmake --build build
build/ob_tests          # 75 tests
build/ob_bench          # speed
build/orderbook         # the exchange: type commands, Ctrl-D to stop

python3 check.py        # checks your version in mine/, and says what to write next
```

| Folder | What |
|---|---|
| `engine/` | The reference C++: matching engine, accounts, text protocol, journal. Tests in `engine/tests/`. |
| `guide/` | The guide (HTML and PDF), built from the source by `python3 guide/build.py`. |
| `drills/` | Twenty short C++ programs to read and type, with a page to type them in. |
| `check.py` | Compiles and tests your own engine, in writing order. |
| `attacks/` | Scripts that try to break the engine and the gateway. |
| `platform/` | The web side: gateway, PostgreSQL schema, trading page, market simulator. |
| `HANDOFF.md` | A summary to paste into a new chat. |
