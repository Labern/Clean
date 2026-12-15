## Standing rules — every product, every repo

- **Hit stop.** Labern loves hit stop and wants it used wherever it possibly can
  be. It is a direct descendant of Smash Brothers: at the moment of impact
  everything freezes for a few frames, then the motion carries on. Reach for it by
  default in any animation with a moment of contact: a tick landing, a button
  press, a card dropping, a number arriving, a session starting. Pair it with a
  haptic on a phone. Honour Reduce Motion. Copy this rule into the CLAUDE.md of
  every new project and repo.
- **Graphs you can run a finger along.** On every graph (money, releases, notes
  per day, anything), dragging left or right reads off each data point in turn,
  and the phone gives a haptic tick each time the finger crosses onto another
  point. Labern: "I really like that. It's a premium feel." The figure on show
  changes to the point under the finger and goes back when it lifts.
- **Resize every window you add, then look.** Whenever a feature opens a window
  or a resizable view, render it small and large (the app's own image renderer,
  never a script that drives the screen; see the next rule) and look at the
  result before calling it done: nothing clipped, nothing stranded
  in a corner, content follows the window, sensible minimum size. Labern, 2026-12-03,
  after the Usage Manual window broke on resize: "Do basic tests like this
  whenever you implement a new feature to check that resizing works. On all apps."
- **Feedback and Manual in every app, by default.** Every app gets the Focus
  Feedback and Manual pair (Focus's `FootButton`s, `FeedbackCard`, `ManualPage`;
  reference port: `ClaudeUsageMonitor/Sources/ClaudeUsageMonitor/FeedbackManual.swift`),
  with the app's name in place of Focus. Feedback posts to
  `paradoxica.co.uk/api/feedback`, which emails help@paradoxica.co.uk (subject:
  the app's name in capitals, a space, the first line), falling back to a mailto.
  The Manual starts with a very basic default in plain words, only as many
  sections as the app needs (two, three or four is fine; never eight or nine for
  the sake of it). Always remind Labern to write the real Manual himself. The Manual's
  text lives in a `MANUAL.md` at the app's root, which Labern writes: `# Title`,
  first paragraph = introduction, `## Section` (listed in Contents), paragraphs,
  `- ` lists, a `[link](url)` alone on a line = link button, `<!-- -->` hidden.
  The app reads it at runtime (copied into the bundle at build); never hard-code
  Manual text in Swift. Reference: Usage's `ManualPage.parse`. Labern, 2026-12-03:
  "that's how I'll format them."
- **Labern writes every Manual himself.** "Time to write the manual" means: make
  sure the app reads `MANUAL.md` (above), pre-populate it with a concise, accurate
  draft of what the app actually does, open it for him, and stop. He writes it.
  The draft has as many sections as the app needs (often two to four), never
  eight or nine for the sake of it; it is as long as it should be. Plain words, no
  marketing, and an About section with the company line. Never rewrite text he has
  written; only fill an empty or untouched draft. Labern, 2026-12-03: "All manuals
  need to be written by me, so by definition we need a simple form."
  (Labern, 2026-12-03.)
- **Never make macOS ask Labern for permissions while testing.** No AX scripts,
  `osascript` System Events, or `screencapture` of windows to check UI: each
  run raised an Accessibility or Screen Recording prompt. Check UI with the
  app's own renderer (an `ImageRenderer` path) instead. Labern, 2026-12-03:
  "you keep asking for access to my system settings. Stop doing that."
- **Users' data is theirs alone: private, end-to-end, never ours to leak.**
  Wherever humanly possible, a user's data stays on their device or travels
  encrypted straight between them and the service it belongs to; Labern's
  servers never sit in the path and never hold it. Prefer on-device processing,
  no accounts unless needed, no analytics or third-party SDKs that see content,
  nothing listening on the network, HTTPS only (no exceptions), secrets in the
  Keychain, local files encrypted when they hold anything personal. Anything that
  does leave the device (feedback, crash/breakage signals) carries no user
  content and is declared in the privacy policy. Treat a design that would put
  user data on our side as a bug. Labern, 2026-12-03: "As much as humanly
  possible I never, ever, ever want to be responsible for someone's shit getting
  leaked. That's really important to me."
- **Never remove a feature someone enjoys.** When a redesign replaces a look or
  behaviour, keep the old one as an option (Legacy / Original) beside the new
  one; users choose. Labern, 2026-12-03: "it's so important not to remove a
  feature if even a single person is enjoying it."
- **Build output never syncs to iCloud.** ~/Desktop is in iCloud Drive. Build
  folders (`.build`, `DerivedData`, `target`, `dist` scratch) go in `*.nosync`
  folders, which iCloud skips, with a symlink back to the usual name. List
  `*.nosync` in `.gitignore`. When iCloud is full, `bird` and `fileproviderd`
  loop at ~100% CPU retrying uploads. Check `brctl quota` before blaming an app
  for CPU. Labern, 2026-12-03.
- **"Don't let me ship before X" means a gate, not a note.** Each app keeps
  a `SHIP_BLOCKERS.md`, and its release/production build refuses while an
  unticked `- [ ]` item is on it (Usage's `build_app.sh` is the reference).
  Labern, 2026-12-03: "Don't let me ship the app before fixing that."
