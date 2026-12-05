# OrderBook();

A C++23 exchange that Labern hand-writes as a course. Priority order, his words: a lesson, an app, something to
build on. His knowledge of C++ comes before everything else here.

## Rules

- **Add no code to `engine/` without his permission**, and explain why when asking. It must stay pure, clear,
  professional, human C++. General principles over the latest tricks.
- His own version lives in `mine/` (not committed). Never write it for him. Check what he sends against `engine/`
  and explain: the choice, the alternatives, what each costs. Plain English, no acronyms, short paragraphs.
- Order of work is code, then the command line, then the web page. The web side (`platform/`) is parked until he
  asks.
- The look is the Focus design language: white on black, Graphik then Inter, a white rule under headings, no
  shadows, colour only for meaning (green bid, red ask). No explaining lines under features.
- Read `/LESSONS.md` before changing anything and add to it when something breaks.

## Commands

```
cmake -S . -B build -G Ninja && cmake --build build && build/ob_tests     # 75 tests, warnings are errors
python3 check.py engine          # the progress checker, run against the reference: 23 of 23
python3 attacks/attack_engine.py build/orderbook
python3 guide/build.py && node guide/pdf.js     # rebuild the guide, drills page and PDF
```

After any change to `engine/`: run the tests, run `check.py engine`, rebuild the guide (it reads listings and line
counts from the source, and fails if a walkthrough note no longer matches the code).

## Layout

- `engine/include/ob`, `engine/src`: 23 files in three sessions; the order is in `check.py` and `guide/steps.py`.
- `engine/tests`: Catch2, one file per checkpoint. `support.hpp` has the audit.
- `guide/`: `content.html` and `language.html` (text), `steps.py` (per-file notes), `notes.py` (walkthrough
  anchors), `shell.html` and `drills-shell.html` (page and script), `build.py`, `pdf.js`.
- `platform/`: `gateway.py`, `simulator.py`, `history.py`, `stories.json` (real daily closes the histories
  follow), `schema.sql`, `static/index.html`.
- `HANDOFF.md`: summary for a new chat. `docs/COURSE-TEMPLATE.md`: how to make another course this way.

## State (5 Dec 2026)

Reference complete; guide, PDF, drills and checker built. He has written 0 of 23 files. Session 4 (five
weaknesses in the attack report) is his to do after the rebuild. `attacks/attack_gateway.py` has not been run to
completion.
