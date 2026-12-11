# CLAUDE.md

## ALWAYS — end every reply with the live link(s)
Every reply must END with clickable links to the thing currently being worked
on ONLY (its live GitHub Pages URL, plus its code location) — NOT every
project. The user corrected this: "the link of the thing we're working on,
not all the links." Reference list, pick the relevant one(s):
Flap Guard (cat flap chip lock):
- https://labern.github.io/Clean/catflap/
- Code: https://github.com/Labern/Clean/tree/master/catflap
For the kittens project:
- The weight app: https://labern.github.io/Clean/kittens/weight/
- v2: https://labern.github.io/Clean/kittens/v2/
- Original (v1): https://labern.github.io/Clean/kittens/
- Classic weight app: https://labern.github.io/Clean/kittens/weight/classic.html
- Data check: https://labern.github.io/Clean/kittens/check/
- Code branch: https://github.com/Labern/Clean/tree/kittens-v2
For GT7 Endgame:
- The app: https://labern.github.io/Clean/gt7/
- Sector Trainer: https://labern.github.io/Clean/gt7/#/ce
- Code branch: https://github.com/Labern/Clean/tree/master/gt7
C++, read (the C++ reading guide):
- The page: https://labern.github.io/Clean/cpp-read/
- Short PDF: https://labern.github.io/Clean/cpp-read/cpp-read-short.pdf
- Medium PDF: https://labern.github.io/Clean/cpp-read/cpp-read-medium.pdf
- Long PDF: https://labern.github.io/Clean/cpp-read/cpp-read-long.pdf
- Code: https://github.com/Labern/Clean/tree/master/cpp-read
WhereWasI (Windows app: reopens every window where you left it):
- Download: https://github.com/Labern/Clean/raw/master/whereWasI/download/WhereWasI-Setup.exe
- Code + README: https://github.com/Labern/Clean/tree/master/whereWasI
Loops, read (the Claude Code loops guide):
- The PDF: https://labern.github.io/Clean/loops-read/loops-read.pdf
- Code: https://github.com/Labern/Clean/tree/master/loops-read
make-pdf (the skill that makes these guides):
- Code: https://github.com/Labern/Clean/tree/master/.claude/skills/make-pdf
Learning:: (teaching games on paradoxica, code in Labern/paradoxica-hub, not this repo):
- Index of all of them: https://paradoxica.co.uk/experimental/learning/
- Learning to Program: The Descent (memory) https://paradoxica.co.uk/experimental/stack/ ·
  Learning::C++ https://paradoxica.co.uk/experimental/learning-cpp/ ·
  Learning::Rust https://paradoxica.co.uk/experimental/learning-rust/ ·
  Learning::Assembly https://paradoxica.co.uk/experimental/learning-asm/ ·
  Learning::Threads https://paradoxica.co.uk/experimental/learning-threads/
- Teach yourself anything: Recursive Learning (type any subject, get a course in the same engine). THE KEY IDEA,
  11 Dec 2026, in his words and with the design: https://github.com/Labern/paradoxica-hub/blob/main/RECURSIVE-LEARNING.md
- Code: https://github.com/Labern/paradoxica-hub/tree/main/sites/paradoxica.uk/experimental
Add any new page to this list the moment it ships.

## ALWAYS — guides and PDFs for the owner are made with the make-pdf skill
Any guide, explainer or PDF written for the owner is made with `.claude/skills/make-pdf/` (type `/make-pdf`), on
any model. Read its `SKILL.md` first and follow its steps in order. The short form (7 Dec 2026):
- **The look is a script, not a choice.** `python3 .claude/skills/make-pdf/scripts/build.py <folder>` turns
  `<folder>/guide.txt` and `<folder>/sources.tsv` into the PDF, in the OrderBook look (white on black, DM Sans,
  a white rule under headings, colour only in code). Never write HTML or CSS for a guide. Never change the look.
  His words: "OrderBook's pdfs are superior in every way"; "I didn't tell you to add any purple or other colours."
- **The model writes only `guide.txt`**, in the markup in the skill's `reference/markup.md`, matching the
  finished parts in the skill's `example/`.
- **The build refuses to finish** if a listing does not compile and run, if a listing that was not run does not
  say so, if any section lacks an `@sources` line, or if one of his rules it can test is broken (a full stop in a
  title, an emoji, "PARADOX" alone, `using namespace`, text that would be dropped).
- **His rules are in the skill's `reference/rules.md`**: English before code, examples that are his, nothing
  invented, no abbreviations, short paragraphs, his code layout. Read all of it before writing.
- **Every fact is read in a named source that day, or cut.** Then a second agent that did not write the guide
  checks each section against its source.
- **Look at every page** of the PDF before sending it. Fix by changing the words.
- **Deliver in Clean**: the guide's folder on `master`, the PDF in the same folder name on `gh-pages`, the link
  added to the list above, the live link checked.
Guides made this way: `loops-read/` (first), and the long guide in `cpp-read/` (same look, earlier builder).

## ALWAYS — read and update LESSONS.md
`LESSONS.md` (repo root) records every bug and error we've hit, why it happened, and the rule that prevents it.
Read it before building or changing anything, in every project. The moment something breaks, add an entry
(what we saw, why, the fix, which rule) before replying. The owner's words (30 Nov 2026): "Any error we come
up against, ever, or any bug, make a note of it ... so that we don't need to do it again."

## Project
A sandbox directory, not a formal app. Currently contains a single static
demo page (`index.html`) built during a Claude Code session — a hero
section plus a "how Claude Code works" explainer section, pure HTML/CSS/JS,
no build step, no dependencies.

## Structure
- `index.html` — the whole site (inline `<style>` and `<script>`, no separate
  assets). Open directly in a browser, no server needed.
- `file` — an empty test file from early in the session. Safe to ignore or delete.
- `ClaudeUsageMonitor/` — a macOS menu bar app (Swift Package, SwiftUI) showing
  a live "% of Claude plan used" gauge. See its own section below.
- `fullres/` — FullRes: send photos/videos via WhatsApp at original quality
  (share-as-document trick, zero compression). Single-file web app, live at
  `labern.github.io/Clean/fullres/`. See `fullres/CLAUDE.md`.
- `restore/` — Revive: drop in scanned photographs (one or a hundred), get them
  back cleaned, sharpened, colourised. Live at `labern.github.io/Clean/restore/`.
  **No longer single-file**: `index.html` (UI) + `engine.js` (compute core,
  shared) + `worker.js` (runs every heavy stage off the main thread) + `ort/`
  (vendored onnxruntime-web) + `colorize.onnx` and `models/` (quantised model
  weights). Nothing is uploaded — the models come to the photograph.
  - Classical DSP does the cleanup: dust, scratches, fade, cast, grain, upscale.
  - Two learned models do what classical cannot, **both on by default**:
    GFPGAN for faces (the only thing that can fix focus) and DDColor for colour.
  - See `restore/CLAUDE.md` before changing anything. Its suite
    (`node restore/tests/run.mjs`, 71 assertions) must stay green, and the
    calibrated constants documented there each encode a real bug — don't
    "tidy" them. Read in particular the sections on orientation, on the two
    bugs that presented as "it does nothing", and on the do-no-harm gate.
- `kittens/` — Misato & Pen Pen tracker (age, weight chart, moments, food,
  to-dos, shopping, Ring cam framework, photos), encrypted two-phone sync.
  Live at `labern.github.io/Clean/kittens/`. See `kittens/CLAUDE.md`.
- `Raven/` — a dashboard for the Tesla's own browser (2019 Model S Raven):
  Google Maps → send to nav, WhatsApp names on screen, Spotify control, drive
  stats, live-location sharing. OEM Tesla look (Universal Sans/Inter, Tesla
  neutrals, one blue). ES modules, no build; `node Raven/tests/run.mjs`.
  Live at `labern.github.io/Clean/Raven/`. See `Raven/CLAUDE.md`.
- `pica/` — PICA: screenplay editor that imports Final Draft PDFs and reproduces
  them identically, with the full Tab/Enter typing grammar. Single-file web app,
  live at `labern.github.io/Clean/pica/`. See `pica/CLAUDE.md` — its fidelity
  test (`node pica/tests/run.mjs`) must stay at 100% on every engine change.

- `gt7/` — GT7 Endgame: Gran Turismo 7 companion (next-move engine, 25 track
  guides on real OSM geometry, garage + credit engine, academy, wheel lab,
  heritage). ES modules, no build; `node gt7/tests/run.mjs`. Deployed via the
  `gh-pages` branch to `labern.github.io/Clean/gt7/`. See `gt7/CLAUDE.md`.

- `catflap/` — Flap Guard: spec/mock-up page for a ~£22 ESP32 + WL-134 FDX-B
  reader + servo add-on that keeps the kittens (Misato, Pen Pen) from exiting
  via the existing 4-clip cat flap. Rule: exit locked by default, any non-kitten
  chip unlocks 4 s, a kitten read locks + vetoes 15 s. Single file, deployed to
  gh-pages `/catflap/`.

- `ribbit/` — Ribbit: kawaii frog pet born from a lily (treats, cuddles,
  shop, decorating, friends, bakery, growth, day/night/rain). Single-file PWA,
  live at `labern.github.io/Clean/ribbit/`. See `ribbit/CLAUDE.md`.

- `whereWasI/` — WhereWasI: Windows tray app that remembers every app window's
  position, size, monitor and maximised state and puts it back when the app
  reopens (any app: all browsers, Word, Explorer...). Rust + `windows-sys`,
  cross-compiled here (`cargo build --release --target x86_64-pc-windows-gnu`,
  needs `mingw-w64`), per-user NSIS installer (`makensis installer/WhereWasI.nsi`)
  written to `whereWasI/download/WhereWasI-Setup.exe`, which the README links to.
  `cargo test` covers the slot-matching logic. Unsigned, so testers see
  SmartScreen ("More info -> Run anyway"). Feedback opens a prefilled issue on
  this repo. Wine aborts in the cloud container, so every real run is on a PC.

- `loops-read/` — "Loops, read": an 18-page guide to Claude Code's loops (`/goal`, `/loop`, `/schedule`,
  workflows) written for the owner from Anthropic's article and the documentation, with examples from this
  repository. `guide.txt` + `sources.tsv` in, `loops-read.pdf` out. Built with the make-pdf skill. PDF on
  gh-pages `/loops-read/`. See `loops-read/CLAUDE.md`.

- `.claude/skills/make-pdf/` — the skill that makes guides in the OrderBook look, on any model. `SKILL.md` (the
  steps), `scripts/build.py` (the look and the checks), `reference/rules.md` (his rules), `reference/markup.md`,
  `example/` (two finished parts to match), `assets/` (DM Sans, his logo). `.claude/skills/` is tracked in git;
  the rest of `.claude/` is not.

- `iOS/` — the iOS app pipeline (nested **private** repo, `github.com/Labern/iOS`,
  gitignored here). XcodeGen template + `bin/ios-*` scripts: scaffold, run in the
  Simulator, test, install on a phone, upload to TestFlight. New iPhone apps live at
  `<Project>/ios/`. See `iOS/README.md`.

## Commands
Top-level dir: none — `index.html` is static, just `open` it.
For `ClaudeUsageMonitor/`, see that subsection.

## Conventions
- Keep `index.html` a single self-contained file unless the project grows
  enough to justify splitting out CSS/JS — don't add a build tool prematurely.
  (`restore/` has outgrown this and is now several files; that was forced by
  needing a Web Worker, which cannot share code with the page any other way.)
- The terminal/monospace house style below applies to the older pages.
  `restore/` deliberately departs from it — plain system font, near-monochrome
  — because it was rebuilt to put the photograph first and the chrome nowhere.
- Visual style: dark gradient background, monospace/terminal-flavored type,
  teal/violet/pink accent palette (`#5eead4` / `#a78bfa` / `#f472b6`), glassy
  bordered cards. Match this look across both the webpage and the menu bar app.

## ClaudeUsageMonitor (macOS menu bar app)
A SwiftUI `MenuBarExtra` app that estimates "% of your Claude plan used" as a
gradient gauge, instead of showing raw tokens/dollars (explicitly what the
user did *not* want as the headline metric).

- **Data sources:**
  - Local token usage: tails every `~/.claude/projects/**/*.jsonl` transcript
    on this Mac every second, dedupes by message id, and converts tokens to
    an internal "weighted cost" using real per-model pricing + cache
    read/write multipliers (`App.swift`). This $-equivalent is never shown
    to the user directly — it's only the unit used to interpolate drift.
  - Real plan %: there's no public API for an individual's Claude.ai plan
    quota. Instead, the app embeds a logged-in `WKWebView` (`WebScraping.swift`)
    — user logs into claude.ai once, picks the % element on their usage page
    by clicking it, and the app stores that CSS selector + URL. A headless
    `WKWebView` then re-reads that selector immediately after every turn
    (throttled to once every 12s via `scrapeCooldown` so a burst of tool
    calls in one turn doesn't fire repeated page loads), plus a 60s safety-net
    timer in case turns are infrequent. No fixed long-interval polling.
  - Calibration: each time a fresh % is scraped, the app computes
    `% delta / weighted-cost delta` since the last scrape to learn a
    "percent per dollar-equivalent" factor, then uses that factor to
    interpolate the live % between scrapes based on local token activity
    (this part already updates every second, independent of scrape timing).
- **Insights window** (`Insights.swift`, opened via the sparkle icon in the
  popover): scans every local `.jsonl` transcript across all projects,
  groups by session/conversation, and surfaces rule-based recommendations —
  busiest conversation, cost concentration, cache-reuse efficiency, % of
  plan burned across recent sessions, and rising cost-per-turn trend. No
  LLM call involved, purely local statistics over real token data.
- **Packaging:** must run as a proper `.app` bundle, not the bare binary —
  WKWebView's persistent cookie/session storage is keyed to the bundle
  identifier. Build with `./build_app.sh` (wraps `swift build -c release`,
  writes `Info.plist` with `LSUIElement` so there's no Dock icon, ad-hoc
  codesigns). Launch via `open ClaudeUsageMonitor.app`, not the raw binary.
- **Persisted state:** `~/Library/Application Support/ClaudeUsageMonitor/state.json`
  (sync anchor, calibration factor, saved selector/URL).
- **RECENT TURNS list & time labels** (in `App.swift`):
  - `recentTurns` is kept sorted by `timestamp` descending (NOT by file /
    processing order). On launch the tailer reads every transcript's full
    history from offset 0, so without the sort a background session processed
    last would push the live turn off the top — this is what caused "it shows
    sonnet when I'm on opus": a background Sonnet turn was displacing the live
    Opus one. `lastTurn` / `lastTurnPercentImpact` only update when the incoming
    turn is the chronologically newest.
  - Transcript timestamps carry fractional seconds (e.g.
    `2026-06-18T00:37:42.925Z`). Parse them with `parseUsageDate`
    (`UsageCore/DateParsing.swift`), NOT a bare `ISO8601DateFormatter` — the
    bare formatter silently fails on fractional seconds and falls back to
    `Date()`, making every turn read as "now"/stale. `parseTurnUsage` uses
    `parseUsageDate`; there's a regression test in `UsageTests.swift`.
  - `relativeTime(_:relativeTo:)` has seconds-level granularity ("just now"
    <5s, "Xs ago", "X min ago", "X hr ago", "X days ago") and is ALWAYS
    computed from the real timestamp — never hardcode "just now" for a row
    (the user is sensitive to fake/stale labels; see auto-memory).
  - Refresh re-ages the labels: `UsageMonitor.now` is a `@Published Date`
    bumped in `refreshNow()` and threaded into `RecentTurnRow` as an input.
    SwiftUI memoizes a row's body and won't re-run `relativeTime` unless one of
    the row's inputs changes, so the reference date must be passed in explicitly.
  - `<synthetic>` appears as a `model` value in some transcript lines (zero-token
    system messages); it has no pricing entry so `weightedCost` is 0 — harmless.
- **Known fragility:** the scraper depends on Anthropic's usage-page DOM
  structure not changing. If auto-sync starts failing, the UI surfaces
  "Reconnect" so the user re-picks the element — there's no way to make this
  more robust without an official API.

## Gotchas
- This is now a git repository (`main` is the primary branch; work has happened
  on `master`). History is shallow — there's still little to fall back on, so be
  careful with large rewrites.
- `main.swift` is intentionally named `App.swift` in this package — Swift
  treats a file literally named `main.swift` as implicit top-level code,
  which conflicts with the `@main` attribute used here.

## Do NOT
- Don't introduce a framework/bundler for what is currently a one-page demo.
- Don't delete `file` or `index.html` without checking with the user first —
  this directory's contents were built interactively and may still be in use.
