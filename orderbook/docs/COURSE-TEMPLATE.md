# Making another course like this one

Notes from building OrderBook();, kept so the next course (a game engine, say) starts from what worked.

## The shape

1. **A finished reference first.** Build the whole thing, run it, attack it. Only then write the course. Every
   listing in the guide is read from the real source, so the guide cannot teach code that does not compile.
2. **A small core the learner writes; everything else built around it.** Here: about 1,000 lines of real C++ in 23
   files. The web page, database and simulator are not part of the typing. The core has one way in and one way out
   (lines of text), so anything can be built around it without touching it.
3. **An order of files where each needs only the ones before it**, and something runs early. Here the fourth file
   is the first with tests. A learner who cannot run anything for an hour loses interest.
4. **A checker that follows the same order.** `check.py` compiles the learner's file alone, runs the reference tests
   against their code as soon as there is something to test, shows the first failure, and names the next file.
   It uses plain compiler commands, the ones the toolchain lesson teaches, so nothing is hidden.
5. **Tests as the examiner.** Written to be read: one rule per test, named in plain English. The rebuild from
   memory is done when the same tests pass.
6. **The build file is written by hand too, and from the first day.** It starts as a skeleton in the toolchain
   lesson and gains a line with each source file, as a professional's does. The checker reads it on every run and
   says when it has fallen out of step. The reference's build file must reach into no other folder, so that the
   same text builds the learner's.
7. **The course is tested the way it is taken.** `check_journey.py` starts from an empty folder, adds the files in
   order, grows the build file by the guide's schedule, and fails if any stage does not build, test and pass.
   Version 1 passed every check on the finished code and would still have stopped its learner at file 8.
8. **Weaknesses left in on purpose.** Attack the reference, fix real bugs, and leave the hardening as a later
   session. Finding a defence teaches more than copying one.

## The guide

- **Read-first sections before any code:** the domain's vocabulary (with a small live toy to try it on), the
  toolchain by hand, the design on one page.
- **The toolchain lesson is a set of numbered steps at the keyboard, and it is complete:** every tool named and
  explained where it first appears; compile, link, libraries; the three moments an error can happen; the old build
  tool and the current one; the debugger; and a field guide to cloning and building someone else's project. The
  aim is that the learner can use the language like a professional, not only write this one program.
- **Every command and every error message in the guide was run first.** What a program printed is shown in its own
  plain style (`<samp>`), not coloured as code.
- **Walkthrough per file:** notes on the left, code on the right; each note is anchored to a piece of the source
  text and lights up its lines. Anchors are text, not line numbers, so they survive reformatting, and the build
  fails loudly if one stops matching.
- **Each file says three things:** why it comes now, what was chosen and what the alternatives cost, and what the
  learner practises.
- **One language section** covering the language itself, each topic pointing at where the project uses it.
- **Line counts are computed, never typed.**
- **A PDF from the same page** with a print stylesheet, in a full and a short edition. The owner on this format:
  "The PDF, its formatting, and its structure are out of this world. We could use this not only for future
  projects, but also printed materials, and maybe even as a product worth selling." Keep it: A4, true black,
  DM Sans for reading, GitHub Dark for code, a white rule under headings, numbered sections, page numbers in the
  footer. `guide/shell.html` holds the print stylesheet and `guide/pdf.js` renders it.
- **It must work on a tablet.** The walkthrough stays side by side down to 760 pixels wide, nothing depends on
  hovering, and the navigation becomes a bar across the top.

## What the owner asked for, in his words

- "Professional grade." "True human code, no AI shortcuts." "I should be able to read it."
- "Anything above 1,000 lines needs a BIG reason."
- "The best possible choice should be made at all times: a struct when struct is best, a class when class is best,
  and why each int is best."
- "Focus on general principles, not the latest tricks."
- "Only add extra code with my permission and explain why."
- "A lesson, an app, something to build on", in that order.
- Order of work: code, then the command line, then the web page.
- Use the real terms of the domain and explain them.
- Show a to-do list while working, and give an estimate when the work is long.
- Two folders, each its own editor window: the finished code, and his own from scratch, "dir by dir, line by
  line, file by file".
- Syntax highlighting wherever code appears, in his own editor's theme. No exceptions.
- The brand font is for the wordmark and UI, not for pages of reading text.
- Black means #000. A full PDF of 144 pages is too long to be the only one: make a short edition too.
- Names are spelled out. "/ob is absurd." A folder, a namespace or a variable is named so that a stranger can read
  it; an abbreviation only when it is the word people already say.
- Every tool explained where it occurs. "This course should have me using C++ like a pro"; "I should know how all
  of it works and be able to git clone" other people's code.
- He writes the build file himself.
- "Where CLI puts output, it should be clear to read." A program a person types into answers in colour and in
  words, and tells its input from its output; a program reading it gets the bare format. And every command in the
  guide is explained at the moment it is typed: he created a stock without knowing it.
- An optional first step that proves the learner's machine: copy the finished code, run the checker on the copy.
- "This whole course design is glorious, should be saved, and used."

## What went wrong, so it does not again

See `LESSONS.md` at the repository root (5 December 2026 entries). In short: keep a service's data where its own
user owns it; never queue millions of database rows in memory; reproduce a "break" by hand before reporting it;
check a Mac build from Linux with Clang and libc++, not Clang and the GCC library; spell names out; walk the
course from an empty folder before calling it finished; and when a change is meant to change nothing, prove it by
feeding the old and the new program the same input and comparing every byte.

## For a game engine

The same shape should carry over: a small deterministic core (a fixed-timestep world update: input in, state out),
tests that audit invariants after every step, a command-line or headless runner before any window, and the
renderer built around it. The order book's "events out" becomes "draw commands out".
