# CLAUDE.md

## ALWAYS — end every reply with the live link, never the code
Every reply must END with the clickable link to the live site of the thing
currently being worked on ONLY — NOT every project ("the link of the thing
we're working on, not all the links"). **Never a link to the code**, and when
the thing has no live page yet, no link at all (Labern, 2026-11-18: "I don't
need a link to the code either. Send me the link to the site, or nothing.").
Reference list, pick the relevant one (the Code lines are for you, not for
replies):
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
For the PARADOXICA dashboard (the site; the same data as the PARADOX HQ app):
- https://paradoxica.co.uk/dash/
- Code: https://github.com/Labern/paradoxica-hub/tree/main/dash (private)
For PARADOX HQ (iOS app, no web page of its own; when the work is about syncing, the dashboard link above is the one to give):
- Code: https://github.com/Labern/Clean/tree/claude/dazzling-cerf-y7p4jg/paradox-hq
Add any new page to this list the moment it ships.

## ALWAYS — hit stop in animation (every product, present and future)
Labern loves hit stop and wants it used wherever it possibly can be. It is a
direct descendant of Smash Brothers: at the moment of impact everything freezes
for a few frames, then the motion carries on. Reach for it by default in any
animation with a moment of contact — a tick landing, a button press, a card
dropping, a number arriving, a session starting. Focus's session pill already
does it (zop, hit stop, zip). Pair it with a haptic on the phone. Honour Reduce
Motion. Carry this rule into the CLAUDE.md of every new project and repo.

## ALWAYS — graphs scrub with a haptic (every product, present and future)
On every graph (money going up, releases pushed, notes written in a day,
anything), dragging left or right reads off each data point in turn, and the
phone gives a haptic tick each time the finger crosses onto another point.
Labern: "I really like that. It's a premium feel." The figure on show changes to
the point under the finger and goes back when it lifts. In SwiftUI:
`chartXSelection` plus `.sensoryFeedback(.selection, trigger:)` on the picked
point, as in `paradox-hq/ios/Sources/MoneyView.swift`.

## ALWAYS — keep the Mac's global rules in step (Mac sessions only)
`global/standing-rules.md` holds the rules that apply to every repo, not just this
one. `~/.claude/CLAUDE.md` on the Mac is what carries them into other repos, and a
cloud session cannot reach that file. So at the start of any session running on
the Mac, run `global/install.sh` (idempotent: it replaces only its own marked
block). When Labern gives a new rule for "everything" or "all future products",
add it to `global/standing-rules.md` as well as here, and run the script if on
the Mac.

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

- `paradox-hq/` — PARADOX HQ: the iOS app that runs the company (Today, Money from
  Stripe, Projects with tickable Focus lists, Company deadlines, Face ID). SwiftUI,
  `paradox-hq/ios/`, built and screenshotted by `.github/workflows/paradox-hq-ios.yml`.
  See `paradox-hq/CLAUDE.md`. Moves to the company's private repo when that exists.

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
> **New vision (2026-12-02):** Labern updated Usage with a new ★★★★★ × PARADOX
> design: black, white and one grey, Graphik and Canela, the real mark, hairlines,
> no green on black. The full spec is `ClaudeUsageMonitor/DESIGN.md`; read it before
> touching the UI. The older terminal/teal notes below describe the Legacy look only.
> See also: Focus (the same brand rules, `~/.claude/DESIGN-PRINCIPLES.md`).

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
- **Limit resets and Credits (2026-12-03):** both come from
  `/api/organizations/{org}/usage?cedar_ember=1`. Without `cedar_ember=1`, the
  `cedar_ember` block is null. Resets are in `cedar_ember.grants`, parsed by
  `UsageCore/ResetsCredits.swift`. The popover shows "Resets N" with details on
  hover. When you're out of usage, the white bar adds a line, "N resets available ·
  Use one on claude.ai ↗", that opens claude.ai/settings/usage. Every reset clears
  `five_hour`. Credits come from `spend` and are hidden by default (`showCredits`,
  Settings › Developer). Labern called the current line crude; it gets a redesign
  before shipping.
- **Ship gate:** `ClaudeUsageMonitor/SHIP_BLOCKERS.md`. `./build_app.sh
  --production` refuses to build while it has an unticked `- [ ]` item. Add
  anything Labern says must be fixed "before we ship" there.
- **Presets** in Settings › Menu bar are a two-column grid (`PresetPicker`), never
  right-aligned lines.
- **`/api/debug-sniff`** (personal build, loopback only) loads claude.ai/settings/usage
  in a hidden web view and returns every /api/ call it makes. Use it to find where
  claude.ai gets a figure, rather than guessing.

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
