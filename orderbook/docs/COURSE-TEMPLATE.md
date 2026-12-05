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
6. **Weaknesses left in on purpose.** Attack the reference, fix real bugs, and leave the hardening as a later
   session. Finding a defence teaches more than copying one.

## The guide

- **Read-first sections before any code:** the domain's vocabulary (with a small live toy to try it on), the
  toolchain by hand, the design on one page.
- **Walkthrough per file:** notes on the left, code on the right; each note is anchored to a piece of the source
  text and lights up its lines. Anchors are text, not line numbers, so they survive reformatting, and the build
  fails loudly if one stops matching.
- **Each file says three things:** why it comes now, what was chosen and what the alternatives cost, and what the
  learner practises.
- **One language section** covering the language itself, each topic pointing at where the project uses it.
- **Line counts are computed, never typed.**
- **A PDF from the same page** with a print stylesheet.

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

## What went wrong, so it does not again

See `LESSONS.md` at the repository root (5 December 2026 entries). In short: keep a service's data where its own
user owns it; never queue millions of database rows in memory; reproduce a "break" by hand before reporting it;
check a Mac build from Linux with Clang and libc++, not Clang and the GCC library.

## For a game engine

The same shape should carry over: a small deterministic core (a fixed-timestep world update: input in, state out),
tests that audit invariants after every step, a command-line or headless runner before any window, and the
renderer built around it. The order book's "events out" becomes "draw commands out".
