# C++, read — where the work stands

Written so the work can be picked up from here at any time. Update after every finished step.

## His instructions, in his words (7 Dec 2026)
- Three versions: short, medium, long. "Write all three, and add libraries to the long version." Interface libraries last.
- Reading, not typing. English before code. Examples he cares about. Tesla, plane, game engine throughout.
- "Font should be at 150% of what my 100% on Chrome is." "Make the HTML the size I asked for." (every screen, phone too)
- "They should be clickable as links on GitHub. In /Clean." Source on master, live copy on gh-pages, folder cpp-read.
- "OrderBook's pdfs are superior in every way. Keep these as they are, but note this." Short and medium stay.
  The long guide is built in the OrderBook look: DM Sans, white on black, white rule under headings, A4 portrait,
  10.2pt text, 7.8pt code, colour only in code. No purple, no pills, no gradients.
- "Let me also search by subject or theme so I can skip to templates, ints, classes, enums, and so on."
- "When I close Mac, keep running this command. Do not lose your place. Set-up a to-do list to complete all steps."
  With the Mac closed, Downloads cannot be reached: deliver in chat and on GitHub, and to Downloads when it is back.

## Files
- /home/claude/cpp: engine.py, card_a/b/c.py (rows), explain.py (English), build_short.py, build_medium.py,
  build_html.py (page; build(medium_html="auto", long_html=..., pdfs=(...))), build_long.py (long PDF + deep parser).
- deep/*.txt: deeper sections. Markup is described at the top of build_long.py. Programs go to src/long, outputs to run/long.
- deep/sources.tsv: extra sources for the long guide, one per line, text TAB url.
- Repo clone: /home/claude/clean (master). gh-pages worktree: /tmp/ghp (re-create with `git worktree add /tmp/ghp gh-pages`).
- Artifact: slug 76d73fdc-bdb8-4849-85b3-98a5ffb9a1cb. Read its current version with get_artifact before publishing.
- OrderBook reference: /tmp/ghp/orderbook/guide/ (index.html has the CSS; two PDFs).

## Done
- Short PDF (76 landscape pages) and medium PDF (157), delivered to Downloads/cpp-read, chat, GitHub.
- Page with Short and Medium tabs at 150%, on the artifact and at https://labern.github.io/Clean/cpp-read/
- deep/a.txt to e.txt: parts 1 to 22 (57 sections, all programs pass). Long PDF builder works in the OrderBook look. A 156-page draft went to chat at 03:58.
- Page: 150% on every screen, search by subject, live on the artifact and GitHub.

## Done since (04:25)
- Parts 1 to 23 written (66 sections). Long PDF 226 pages, Long tab on the page, subject index, all delivered to chat and GitHub.
- 16:15: Downloads/cpp-read on the Mac now has index.html, cpp-read-long.pdf and code/long (67 files).
- 16:15: text size slider added to the page (4 notches, first is the original size and the default, last is 150%). Live on the artifact, GitHub and Downloads.

## Original list (all done except the Downloads copy)
1. Page: remove the phone-only smaller size; add search by subject; republish (artifact, GitHub).
2. build_long.py: fix the syntax error in render() (triple-quoted footer inside a triple-quoted write), test with
   `python3 build_long.py only=init only=reading`, look at the pages.
3. deep/b.txt: references (2 sections), memory (5), classes (2).
4. deep/c.txt: special (5), operators (2), ownership (5).
5. deep/d.txt: inheritance (2), functions (2), templates (3), containers (2), algorithms (2).
6. deep/e.txt: text (2), errors (2), building (2), machine (2), threads (2), dialects (2), realcode (2).
7. deep/f.txt: libraries. Unreal (4 sections), SDL 3, Dear ImGui, Qt 6. Check calls against current docs or headers.
8. Long tab in the page (same markup as medium plus deeper sections, OrderBook look scoped to #tab-long).
9. Subject index in the long PDF. Deliver long PDF: chat, GitHub (master + gh-pages), Downloads when reachable.
10. Update cpp-read/CLAUDE.md and the root link list; memory: record the guide in /areas/cpp-learning.md.

## Facts checked and where
- JSF AV Rules quoted so far: 8, 119, 142, 143, 175, 185, 206, 208 (seen in the document). 209 not yet seen: do not quote until checked.
- C++26: technical work finished March 2026, approval ballot not unanimous, finished again November 2026 (Herb Sutter's trip reports).
- Sanitizers: g++ only on the build machine (clang's are not installed). Real reports captured in /tmp may be gone: re-run.

## 8 Dec 2026: the short guide rewritten
- His words: "Your resource on C++ wasn't good enough. Make a better one — the short version — that is longer than the current
  short one, but uses better examples and more detail." "Spend time at the end focusing, one by one, on templates, operator
  functions, special member functions." Then: map, unordered_map, cin, istream, >>, iterators, what ::iterator really is,
  .find, pairs in maps, vectors; "at the top: templates"; every class word (virtual, explicit, inline, override, polymorphism);
  "the STL in immense detail".
- Done: `make/short2/*.txt` (32 parts), `make/build_short2.py`, `code/short/`, Short tab of `index.html`, `cpp-read-short.pdf` (167 pages).
- Not done: the medium PDF still renders `!=` with a ligature. Language facts were checked by compiling and running the
  programs; Epic's coding standard was read on the day; the other where-it-is-used notes are carried over from the first edition.
