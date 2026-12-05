# OrderBook();

A C++23 exchange that Labern hand-writes as a course. Priority order, his words: a lesson, an app, something to
build on. His knowledge of C++ comes before everything else here.

## Rules

- **Add no code to `reference/` without his permission**, and explain why when asking. It must stay pure, clear,
  professional, human C++. General principles over the latest tricks.
- **Names are spelled out.** The first version called the project `ob` in its folder, namespace and build, and he
  could not tell what it was: "/ob is absurd ... I literally told you to avoid mistakes like this from the very
  beginning." An abbreviation is allowed only when it is the word people already say (GBP, id). Read every name as a
  stranger would.
- **Wherever the command line prints, the output must be clear to read.** His rule, 5 Dec 2026: "where CLI puts
  output, it should be clear to read. You used colours in the guide, so you already know this makes sense." At a
  terminal the engine answers in bold and colour (green done, red refused, yellow left the book, cyan a trade) with
  a dimmed line under each event saying what it means and what each field is. Through a pipe it prints the bare
  wire format, because programs read that. The same goes for every tool here: say what happened, in words.
- **Explain what a command does at the moment the learner types it.** He typed `SYMBOL PEN 0.01` without knowing it
  created a stock, and read `BUY 1 1 PEN 10 10.00` as "magic number gibberish". Every session in the guide says what
  each line does and names each field. He does not want the syntax changed; he would rather it used words (see
  Ideas).
- **Every tool is explained where it first appears**: clang, make, CMake, Ninja, Catch2, lldb, clang-format. His
  words: "this course should have me using C++ like a pro", able to "git clone" other people's code and work on it.
- **The people in examples, tests and the trading page are Lemon (account 1) and Sol (account 2).**
- Two folders, each its own VS Code window: `reference/` (finished) and `mine/` (his, made from scratch, not
  committed). He writes 24 files: the build file, `CMakeLists.txt`, then 23 of C++. Never write `mine/` for him;
  `check.py` never writes into it. Check what he sends against `reference/`
  and explain: the choice, the alternatives, what each costs. Plain English, no acronyms, short paragraphs.
- Order of work is code, then the command line, then the web page. The web side (`platform/`) is parked until he
  asks.
- The look: white on TRUE black (#000, never grey, on screen and in the PDF), a white rule under headings, no
  shadows, colour only for meaning (green bid, red ask). No explaining lines under features.
- **The brand font (Graphik) is for the wordmark and UI only.** Long reading text (guide, PDF, drills) is DM Sans.
  His words: "That's for BRANDS and LOGOS: UI. It is NOT for overuse here."
- **Code is always syntax-highlighted, everywhere it appears, no exceptions**: listings, snippets, terminal
  sessions, code inside a sentence, JSON. The look is his VS Code: GitHub Dark, line numbers, coloured bracket
  pairs (`guide/highlight.py`).
- **Money is GBP, written as pounds (10.05) everywhere a person sees it, the command line included.** Inside, the
  engine counts integer pence. `Currency` in `types.h` names the currency once; `protocol.cpp` converts. He said
  GBP from the start: a currency is part of an order book, not a display option.
- **A change he asks for is made everywhere at once** (web page, guide, both PDFs, drills, handoff, README)
  without being asked again. His words: "Any change I request should be updated everywhere, without me asking."
- Before showing him anything visual: screenshot every screen and look at it. He will not accept visual errors.
- Read `/LESSONS.md` before changing anything and add to it when something breaks.

## Commands

```
cmake -S reference -B reference/build -G Ninja && cmake --build reference/build && reference/build/orderbook_tests   # 78
python3 check.py reference       # the progress checker, run against the finished code: 24 of 24
python3 check_journey.py         # the whole course from an empty folder, stage by stage: EVERY STAGE WORKS
python3 attacks/attack_engine.py reference/build/orderbook
python3 attacks/compare_engines.py old/orderbook new/orderbook   # after a change that should change nothing
python3 guide/build.py && node guide/pdf.js && node guide/pdf.js --short    # guide, drills page, both PDFs
```

After any change to `reference/`, the tests, `check.py` or the build-file schedule in `guide/steps.py`: run the tests,
`check.py reference` and `check_journey.py`, then rebuild the guide (it reads listings and line counts from the
source, and fails if a walkthrough note no longer matches the code). A pass on the finished folder proves nothing
about a half-written one: version 1 would have stopped him at file 8, and only walking the course found it.

## Layout

- `reference/CMakeLists.txt`: the build file. It reaches into no other folder, so the same text builds his.
- `reference/include/orderbook`, `reference/src`: 23 files in three sessions; the order is in `check.py` and
  `guide/steps.py`, which also holds the build file's growth schedule (`GROWTH`).
- `reference/tests`: Catch2, one file per checkpoint. `support.h` has the order helpers and needs only commands and
  events; `audit.h` has the audit and needs the exchange. Keep it that way: Session 1's tests must not need Session 2.
- `guide/`: `content.html` and `language.html` (text), `steps.py` (per-file notes), `notes.py` (walkthrough
  anchors), `shell.html` and `drills-shell.html` (page and script), `highlight.py`, `build.py`, `pdf.js`.
- `platform/`: `gateway.py`, `simulator.py`, `history.py`, `stories.json` (real daily closes the histories
  follow), `schema.sql`, `static/index.html`.
- `start/`: the start-here page (links, demo video, screenshots, steps), published at
  https://claude.ai/artifact/1xhhmkrPRtUmPE6YVcoaYU. `HANDOFF.md`: summary for a new chat. `docs/COURSE-TEMPLATE.md`: how to make another course this way.

## Publishing

After any change, rebuild (`python3 guide/build.py && node guide/pdf.js && node guide/pdf.js --short`) and copy
`start/index.html` (links rewritten to `guide/`), `start/media/`, `guide/index.html`, both PDFs and
`drills/index.html` to `orderbook/` on the `gh-pages` branch: https://labern.github.io/Clean/orderbook/. Also
republish the two Claude artifacts.

## Owed to him

- When he finishes the project: a page he can show other people, explaining what OrderBook(); is, what he built
  and why it is impressive. His request, 5 Dec 2026. Build it from his own `mine/` code, his numbers, his tests.
- The showcase film is ready to make, and he does NOT want to see it until he has finished: "I don't want to see it
  until I've actually done it." When check.py shows 24 of 24 on `mine/`, run
  `python3 showcase/make.py --name "Labern"`. It measures his engine (tests, checkers, attacks, speed), films the
  trading page running on it, and writes `showcase/OrderBook.mp4`. Every claim is gated on a measurement; if
  `again/` passes, the film says he rebuilt it from memory. Aim, his words: someone who knows nothing about markets
  or code should think "this is next level".

## Where it lives

He keeps OrderBook(); in the public `Clean` repository on purpose: "it's kind of the crowning achievement of the /Clean
series of projects" (5 Dec 2026). He also said that everything from here on might be private and a company asset:
anything new beyond this course (bots, a platform, a product) goes in a private repository, and nothing of it on
the public GitHub Pages site, unless he says otherwise.

## Ideas he raised, to think about (not challenges yet)

- Trading hours: a stock-market day with an opening auction, a close, and pre- and after-hours sessions. Today the
  engine trades 24 hours a day. He asked not to add it as a challenge yet.
- Slippage: "deeply important". Show it to the person trading, and let them limit it.
- Fees: maker and taker fees, which the engine does not charge yet.
- A command line with words in place of positions (`BUY 10 PEN AT 10.00 AS LEMON`, or named fields). He finds the
  positional form unreadable. It is a challenge card now; do not change the wire format without his say.
- Fairness: arrival order versus the sender's clock; batch mode with a bounded window; a "why didn't I trade" answer.

## What he said about the course itself (5 Dec 2026)

"The PDF, its formatting, and its structure are out of this world. We could use this not only for future projects,
but also printed materials, and maybe even as a product worth selling." And: "This whole course design is glorious,
should be saved, and used." So: do not restyle the PDF or the guide; keep `docs/COURSE-TEMPLATE.md` current, because
the next course starts from it.

## State (5 Dec 2026)

Version 2 (see `CHANGELOG.md`). Reference complete; guide, PDFs, drills and checker built. He has written 0 of 24
files. Session 4 (five weaknesses in the attack report) is his to do after the rebuild. `attacks/attack_gateway.py`
has not been run to completion. Git tags cannot be pushed from a cloud session: version 1 is commit `98a0b27`.
