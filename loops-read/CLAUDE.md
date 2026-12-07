# loops-read — "Loops, read"

A guide to Claude Code's four kinds of loop, written for Labern from Anthropic's article "Getting started with
loops" (30 June 2026) and the Claude Code documentation as read on 7 December 2026. Asked for as: "explains this
... but for me, personally. Same style."

- `guide.txt` — the words, in the make-pdf markup. Edit this, never the PDF.
- `sources.tsv` — the ten sources. Every section of the guide names the ones that back it.
- `loops-read.pdf` — the guide, 18 pages. Live at https://labern.github.io/Clean/loops-read/loops-read.pdf
- `code/` — the two example files shown in the guide (a verify skill for Revive, a `loop.md`). Examples only:
  neither is installed in this repository.

## Building
From the repository root: `python3 .claude/skills/make-pdf/scripts/build.py loops-read`
(`check` after it to run the checks without making the PDF). The build runs `node restore/tests/run.mjs`,
`node gt7/tests/run.mjs` and `node Raven/tests/run.mjs` and prints their last lines into the guide, so it must be
run from a full copy of the repository.

## What to re-check when it is rebuilt
Claude Code changes often. The version numbers, limits and the research-preview labels in the guide are as the
documentation stood on 7 December 2026. Read each source again before changing any figure.

## Deploy
Source on `master`. Copy `loops-read.pdf` to `loops-read/` on `gh-pages`.
