# cpp-read — "C++, read"

A reading guide to the whole of C++, written for Labern, in three lengths (short, medium, long) as PDFs and as
one web page with a tab for each. Live at https://labern.github.io/Clean/cpp-read/

- `index.html` — the web page. Tabs Short / Medium / Long. As you scroll, the note being read lights up its lines
  in the program beside it. A four-notch text size slider in the bar: the first notch is the original size and is the
  default, the last is 150% (his instructions, 7 Dec 2026). Every pixel length in the page's CSS is multiplied by `--s`.
- `cpp-read-short.pdf` — the short guide, rewritten 8 Dec 2026 at his request ("Make a better one", then "We go deep" and
  "the STL in immense detail"): 32 parts, 39 programs, A4 portrait in the OrderBook look. Parts 1 to 13 the language,
  14 to 29 the deep subjects with templates first and the standard library piece by piece, 30 to 32 bits, threads, dialects.
  Source: `make/short2/*.txt`, built by `make/build_short2.py` (markup at the top of that file), programs in `code/short/`.
- `cpp-read-medium.pdf` — landscape pages. Kept as it is. Its code face still joins `!=` into one shape (see LESSONS.md).
- `cpp-read-long.pdf` — the long guide, 226 pages, A4 portrait, in the OrderBook look (DM Sans, white on black, a white
  rule under headings, colour only in code). 23 parts; part 23 is libraries: Unreal, SDL, Dear ImGui, Qt.
- Search: the button at the top right of the page finds parts and notes by subject in the tab that is open.
- `code/` — every example program, clean, as compiled and run.
- `make/` — the generators. `src/*.cpp` are the tested programs; a line ending `//#tag` marks lines a note refers to.
  `card_*.py` hold the rows of each part, `explain.py` the English that comes before each program, `deep/*.txt` the
  deeper sections of the long guide. `build_short.py`, `build_medium.py`, `build_long.py` write the PDFs (HTML →
  Chrome → PDF); `build_html.py` writes the page. Paths inside assume `/home/claude/cpp`.

## Rules for this guide (his words, 7 Dec 2026)
- Reading, not typing. English before code. Never teach through comments. Never use an idea that has not been explained.
- Examples he cares about: the cats (Misato, Pen Pen, Ranni, Big Man), the Tesla, the E92, lap times, the order book.
- Every snippet is valid as shown. A member declaration is only shown inside its class.
- Code layout: Allman braces, spaced operators, every library name written with `std::`, never `using namespace`,
  includes in alphabetical order each with a comment saying what it provides, operator functions with the return
  type on its own line.
- Every claim about Tesla, aircraft or engines is sourced or described as a model. No company code is shown.
- His verdict on the short and medium PDFs: the OrderBook guide PDFs are better in every way; this style added
  elements he did not ask for (the purple and other colours). Kept as they are. The long guide follows the
  OrderBook style.

## Building
`python3 make/build_short2.py check` compiles and runs the short guide's programs and runs the checks;
without `check` it also writes the Short tab into `index.html`, `cpp-read-short.pdf`, and `/tmp/cpp-read-short/out/artifact.html`.
The older builders below are for the medium and long guides.

`python3 build_short.py`, `build_medium.py`, `build_long.py` (add `check` to only compile and run the programs, or
`only=key` for one part), then `build_html.py` for the page (`out/index.html` for the artifact, `out/github.html` for
GitHub, which adds the PDF and file links). `make/STATE.md` records where the work stands.

## Deploy
Source on `master`; copy `index.html`, the three PDFs and `code/` onto `gh-pages` under `cpp-read/`.
