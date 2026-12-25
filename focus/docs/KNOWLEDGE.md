# Project Knowledge — Focus
> Durable, non-obvious knowledge, preserved across compaction. Read at session start.
> Append-merged by the `knowledge` skill: add, refine, supersede; never delete.

## What this project is / current state
- Focus: macOS app (SwiftUI + AppKit) that runs Claude sessions. Super Smart Search (SSS)
  lives inside it: ⌘⇧S opens a floating bar (SSSIsland) that finds the exact open tab,
  window or app and gives one answer; the SSS page in the Focus window is SSSBar.
- Branch `focus/feat-sss-open` (worktree `Clean/.claude/worktrees/focus-sss-open`).
  Release line is `origin/focus/feat-desktop-app`; the "Focus App | Focus Site" session
  merges and installs from it.
- As of 2026-12-03: 0.31.1 installed and pushed (commit 1332451), not yet merged into the
  release line.
  - 0.29.1: ⌘A/⌘C/⌘X/⌘V/⌘Z/⇧⌘Z work in the SSS bar.
  - 0.31.0: "Open Anything" (Experimental, off by default): closed apps, recent files,
    System Settings panes, web search as the last answer; the bar says **Found** or
    **Open**; ⌘↩ reveals a file in Finder. Design artifact:
    https://claude.ai/artifact/TfExondcVeBCjoFcRcZtXL (`docs/sss-open-design.html`).
  - 0.31.1: idle-CPU fix (~20% → ~2.5% with the window open and a session running).
- Next SSS ideas: forgive typos; wake sleeping tabs; window naming still untested on a real
  Chrome window.

## How it works (non-obvious)
- `SSSLens` (sss.swift) has an `alive` flag; its `TimelineView(.animation(..., paused:
  SSSLens.still || !alive))`. Alive = bar shown (island), query non-empty (SSSBar), or
  hover (`SSSLensHover`, used for the sidebar row in desktop.swift).
- `WorkingMark` and `PulseDot` (desktop.swift) run endless loops in Core Animation
  (`WorkingMarkLayer` / `PulseDotLayer`, NSViewRepresentable + CABasicAnimation). When
  `WorkingMark.still` (ImageRenderer renders, selftest, Reduce Motion) they draw a still
  SwiftUI version, because ImageRenderer can't draw NSViews.
- `refresh()` (1.5 s) skips the memory read and redraw unless
  `window.occlusionState.contains(.visible)`.

## Constraints & invariants
- No animation clock at rest (rule in repo CLAUDE.md and global CLAUDE.md). Any
  TimelineView / repeatForever / fast Timer needs a pause condition.
- Never test UI with screencapture, osascript or AX scripts (they raise permission
  prompts). Use the app's ImageRenderer path.

## Gotchas & fixes
- 2026-12-03, ~20% idle CPU: sidebar SSSLens ran `TimelineView(.animation)` at 60 fps
  forever, and each frame triggered `NSHostingView.layout` for the whole window. Session
  WorkingMark (TimelineView) and PulseDot (`repeatForever`) did the same (~10% more).
  Found with `sample <pid> 4`; the hot path was NSHostingView layout from the
  TimelineView.
- A flipped NSView's layer has `isGeometryFlipped == true`: a positive `rotation.z` turns
  clockwise (matches the old SwiftUI rotation). The first try used -2π and spun backwards.
- Set CALayer colours inside `performAsCurrentDrawingAppearance` so light/dark resolve.
- Remaining ~2.5% comes from the 1.5 s refresh and the 0.25 s line timer while a session
  runs.

## Commands & workflow
- `./build.sh --ci` builds only; `./build.sh` installs to /Applications and relaunches.
- `./test.sh`: 58 tests (2026-12-03).
- CPU check: idle 20 s with the window open, then `top -l 6 -s 3 -pid <pid> -stats
  pid,cpu` (expect ~0%); above ~2%, `sample <pid> 4`.
- If git commands run from inside `focus/`, use `git add -A . ../CLAUDE.md`, not
  `git add -A focus`.

## Project-specific decisions (& why)
- Open Anything is Experimental and off by default: Labern wasn't sure yet ("Make this an
  exp. feature"). He wanted the words **Found** / **Open** so it's clear what ↩ will do.
- The SSS icon stays still at rest and moves only when in use. This keeps the decoration
  without the CPU cost.

---
## Changelog
- 2026-12-03 — File created (the PreCompact hook failed): SSS 0.29.1–0.31.1 state, the
  idle-CPU diagnosis and fix, the layer-flip gotcha, CPU measuring workflow.
