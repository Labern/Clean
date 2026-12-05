# Lessons

Every bug or error we hit, once, so it never happens twice. Read this before building anything; add to it the
moment something breaks. Each entry: what we saw, why, and the rule that prevents it everywhere.

## General rules (from the entries below)

1. **Test at the real size.** A thing that works on a 10-page example or a 200-page book can fail on a 2,339-page one.
   Always run the biggest real input before calling it done, not just the sample.
2. **Stream, don't hoard.** Process one item at a time and let it go. Never hold a whole book, file or dataset in
   memory when one page, row or chunk at a time will do.
3. **Compress at the point of creation.** Don't create big raw data now and plan to shrink it later; the crash comes
   before "later".
4. **Store a repeated thing once.** Deduplicate by content (a hash), never by where it appeared.
5. **Trust the source's own data over guesses.** Use the real characters, spaces and numbering the file contains;
   only fall back to inferring from position or size when the data isn't there.
6. **Nothing can loop forever.** Every loop that "keeps trying until it fits" must shrink the problem each pass and
   have a way out.
7. **Never change content to make it pretty.** Reformatting may change spacing and layout, never the words, symbols
   or code. If a rule can't tell, leave it as printed.
8. **A guess about one book is a rule for all books.** When a fix is specific to one source (its colours, fonts,
   quirks), write it so it also holds for the next one, and say in a comment which book taught it.
10. **Check the delivery, not the send.** After copying a file to the Mac, read it back there (checksum) before
    saying it's installed. A "written" reply only means something was written.
9. **Explain a crash from evidence.** Reproduce it, read the actual error, then explain. Don't name a cause (e.g.
   "ran out of memory") until it's confirmed on the machine that crashed.

## Entries

### 30 Nov 2026 · Parser · Segmentation fault on a 2,339-page book
- **Saw:** `parser pp.pdf` read every page, then crashed with "segmentation fault".
- **Why:** pictures were re-captured at 220 dpi and stored uncompressed, every repeat stored again, and the whole
  output PDF was built as one block in memory: 2.5 GB. The PDF library crashed opening a block that size.
- **Fix:** set the PDF in 150-page parts on disk, compress each as it's made, photos as JPEG at 160 dpi, each picture
  stored once by hash, pages read one at a time. Output 97 MB.
- **Rules:** 1, 2, 3, 4, 9.

### 30 Nov 2026 · Parser · Endless loop on long code lines
- **Saw:** a page hung forever.
- **Why:** the line-wrapper could produce a line no shorter than the one it started with, and tried again.
- **Fix:** every pass must make the line shorter or stop; never break inside a string.
- **Rule:** 6, 7.

### 30 Nov 2026 · Parser · `this-> that`, `i=0`, `− >`
- **Saw:** wrong spaces in code.
- **Why:** the book prints code with look-alike characters (− minus, ∗ asterisk, ˜ tilde), so the formatter didn't
  recognise them as C++ and spaced them as unknown symbols.
- **Fix:** swap look-alikes for the real characters in code before formatting; only C-family code is reformatted.
- **Rule:** 5, 7.

### 30 Nov 2026 · Parser · Code boxes split, extra blank lines
- **Saw:** one function broken into two boxes, stray `}` lines.
- **Why:** a blank line inside code was treated as the end of the block.
- **Fix:** a block ends only when normal text interrupts it.
- **Rule:** 5.

### 30 Nov 2026 · Parser · Words run together ("themfromprimary")
- **Saw:** missing spaces in a second book.
- **Why:** spaces were inferred from gaps; that book sets spaces very tight.
- **Fix:** keep every space the PDF really contains; gaps are only a fallback.
- **Rule:** 5, 8.

### 30 Nov 2026 · Parser · Links and introductions shown as code
- **Saw:** "Chapter 23", "§4.5" and whole intro paragraphs in code pills.
- **Why:** "blue means code" was true for A Tour of C++, not for Programming: Principles and Practice, which sets links
  and intros in blue Times.
- **Fix:** blue counts as code only when it isn't in the book's serif text face.
- **Rule:** 8.

### 30 Nov 2026 · Parser · `enum class` as two pills
- **Saw:** one piece of code drawn as two boxes.
- **Why:** the layout engine reports positions word by word; a pill was drawn per word.
- **Fix:** join the pieces of one code span on each line.
- **Rule:** 5.

### 30 Nov 2026 · Parser · Section headings too small
- **Saw:** "1.2 Programs" the same size as "1.2.1 Hello, World!".
- **Why:** level was decided by a fixed size ratio the book didn't meet.
- **Fix:** use the book's own numbering (1.2 section, 1.2.1 subsection); size scales with the text.
- **Rule:** 5.

### 30 Nov 2026 · Parser · Lines swallowed above a box
- **Saw:** "…in some detail in §4.5 and §8.5." missing.
- **Why:** a link's underline counted as part of the picture below, so the picture grew over the text.
- **Fix:** underlines under words are never part of a picture.
- **Rule:** 5.

### 30 Nov 2026 · Parser · Content moved or lost while tidying
- **Saw:** "Windows-based" printed as "Windowsbased"; "Vector." with the full stop inside the code pill.
- **Why:** hyphen and punctuation rules were too eager.
- **Fix:** keep a hyphen after a capital; a final full stop or comma belongs to the sentence.
- **Rule:** 7.

### 30 Nov 2026 · Parser · Crash again after the fix ("Python quit unexpectedly")
- **Saw:** the same segmentation fault, after the fix was "installed".
- **Why:** the copy sent to the Mac was an older file, not the fixed one, and nobody checked. The crash report's
  stack (`pdf_open_document_with_stream`, opening the whole PDF from memory) is the old code's path.
- **Fix:** sent again and verified on the Mac by checksum (12af26df…) and by looking for the new code.
- **Rule:** 10.

### 1 Dec 2026 · Parser · `parser ATourofC++` crashed with a traceback
- **Saw:** "'ATourofC++' is no file", as a Python traceback.
- **Why:** the name was typed without `.pdf` (and a folder of that name exists), and a missing file wasn't handled.
- **Fix:** try the name with `.pdf` added; otherwise one plain line saying what's missing and where it looked.
- **Rule:** a person typing a command never sees a traceback for an ordinary mistake.

### 1 Dec 2026 · Parser · A safety check that switched off the formatter
- **Saw:** after adding a check against bad reformatting, every brace went back to `struct Entry {` (no Allman).
- **Why:** the check rejected any change in line count, and Allman braces always add lines.
- **Fix:** check that no character changed or moved; line breaks may change.
- **Rule:** after adding a guard, rerun a book that worked before and look at it (rule 1).

### 5 Dec 2026 · OrderBook · PostgreSQL died mid-run with "Permission denied"
- **Saw:** the database stopped after a few minutes; every gateway start then failed to connect.
- **Why:** its data directory was in the session scratchpad, whose permissions the sandbox resets. The `postgres`
  user lost the right to read its own files.
- **Fix:** data directory under `/var/lib/postgresql`, owned by `postgres`.
- **Rule:** a service's data lives in a directory its own user owns, never in a shared temp folder.

### 5 Dec 2026 · OrderBook · Gateway used 1.8 GB and would not shut down
- **Saw:** after building weeks of history the gateway sat at 1.8 GB and ignored a stop request for minutes.
- **Why:** eight million database rows were queued in memory, written 10,000 a second by single inserts, and shutdown
  waited for the queue to drain.
- **Fix:** the event log goes in by `COPY`; other rows are grouped by statement; history flushes as it goes. 67 MB,
  3.5 million rows written by the time the page opens.
- **Rules:** 1, 2.

### 5 Dec 2026 · OrderBook · Two attack tests reported breaks that were not breaks
- **Saw:** "BROKEN" for a double-spend test and for a full disk.
- **Why:** the tests were wrong. The first sold into the account's own bid, so self-trade prevention cancelled every
  order, as it should. The second used `/dev/full` as a journal, which reads back as an endless line.
- **Fix:** sell above the bid; fill the disk with a file-size limit instead.
- **Rule:** 9. Before reporting a break, reproduce it by hand and read what the system actually did.

### 5 Dec 2026 · OrderBook · `std::expected` missing under Clang on Linux
- **Saw:** "no template named 'expected' in namespace 'std'" from `clang++ -std=c++23`.
- **Why:** Clang 18 with GCC 13's standard library: that library hides `std::expected` from Clang. With Clang's own
  library (`-stdlib=libc++`, the default on a Mac) it compiles.
- **Rule:** when checking a Mac build from Linux, use Clang with libc++, not Clang with the GCC library.

### 5 Dec 2026 · OrderBook · The PDF was grey, not black
- **Saw:** a "black" PDF whose pages were dark grey; the owner: "the thing is grey not black".
- **Why:** the browser paints the paper's margins in its own dark colour (#121212) whatever the page's background
  is. Instead of finding the cause I matched the whole page to that grey.
- **Fix:** `@page { background: #000 }` paints the margins. The build now measures the margin pixels of the PDF.
- **Rule:** when the output differs from what was asked for, find why. Never move the target to meet the fault. And
  measure a colour; do not judge it by eye.

### 5 Dec 2026 · OrderBook · Shown before it had been looked at
- **Saw:** "clear visual errors": a page taller than the screen with its footer cut off, charts hugging the left
  edge, a label drawn over bars, code in near-monochrome, the brand font used for 144 pages of reading text.
- **Why:** I checked a few screens and called it done.
- **Fix:** an audit script screenshots every screen top to bottom and reports overflow; every sheet was read.
- **Rules:** before showing visual work, look at all of it, not a sample. The brand font is for the wordmark and UI
  only. Code is highlighted everywhere, in the owner's editor theme (GitHub Dark, line numbers, bracket colours).

### 5 Dec 2026 · OrderBook · "I can't even see the files"
- **Saw:** files were "delivered" and the owner could not open them.
- **Why:** I trusted the send. Nothing confirmed he could see anything.
- **Rule:** 10 (check the delivery, not the send). Give a link that opens in a browser, and say plainly where each
  thing is.

### 5 Dec 2026 · OrderBook · The checker passed, then failed, with nothing changed in the code
- **Saw:** `check.py reference` said 23 of 23; after an edit to `check.py` itself it said `catch2/catch_test_macros.hpp`
  not found. Its closing build hint also read `-B main.cpp/build`.
- **Why:** Catch2 is installed in `~/.local` (CMake finds it there), but the checker only asked pkg-config and Homebrew.
  The first run used test programs built earlier; editing the checker made them stale, so they were rebuilt and
  failed. Separately, `name` held the folder and was then reused as the loop variable for each file.
- **Fix:** the checker searches the same folders CMake does (`~/.local`, `/usr/local`, `/opt/homebrew`); the folder
  variable is now `work`.
- **Rules:** a cached pass is not a pass: clear the cache (or touch the tool) and run again before trusting it. One
  name, one meaning, in any one function.

### 5 Dec 2026 · OrderBook · The PDF said "press Fill the book" with nothing to press
- **Saw:** the PDF told the reader to press buttons and hover over things that only exist on screen.
- **Why:** the PDF is printed from the interactive page. The print stylesheet hid the live book but left the sentences
  that pointed at it. The printed stills also came out empty, because print froze each box at the first frame of its
  fade-in animation.
- **Fix:** every on-screen instruction has a paper wording (`.screen` and `.paper`); the PDF shows three stills of the
  live book, each with only the engine lines from that step; print switches off all animation. The build searches
  both PDFs for "Press", "Hover" and "Click".
- **Rule:** a page printed from an interactive page must be read as paper. Search the PDF for words that need a
  mouse, and look at every picture in it.

### 5 Dec 2026 · OrderBook · A folder called `ob`
- **Saw:** the owner could not tell what `include/ob` was ("sounds like obj") and was rightly angry: he had asked from
  the start for names a person can read. The same habit had left `f`, `ioc`, `check` and `log` in the code.
- **Why:** I shortened the project's name to save typing, in the one place a learner types it most. Nobody had read
  the names as a stranger would.
- **Fix:** version 2. `ob` is `orderbook` everywhere: folder, namespace, build names. `f` is `fields`, `ioc` is
  `immediate_or_cancel`, `Exchange::check` is `validate`, `log` is `write_log`. A leftover search over every file
  and inside both PDFs is part of the release.
- **Rule:** a name is spelled out. An abbreviation is allowed only when it is the word people already say aloud
  (GBP, id). Read every name as someone who has never seen the project, before the owner has to.

### 5 Dec 2026 · OrderBook · The course would have stopped its own learner at file 8
- **Saw:** walking the course in an empty folder, the checker refused `order_book.cpp`: "the test would not build
  against your code ... orderbook/exchange.h: No such file". The code was right. Version 1 had this fault too.
- **Why:** `test_order_book.cpp` included `support.h`, and `support.h` included `exchange.h` for the audit, a file
  the learner does not write until Session 2. I had only ever run the checker on the finished folder, where every
  file exists.
- **Fix:** the audit moved to `tests/audit.h`; `support.h` needs only commands and events. `check_journey.py` now
  walks the whole course in an empty folder, file by file, and fails if any stage does not build, test and pass.
- **Rule:** test a course the way it is taken: from nothing, one file at a time. A check that passes on the finished
  thing proves nothing about the half-finished one. Run `python3 check_journey.py` after any change.

### 5 Dec 2026 · OrderBook · The program answered in the same plain text it was sent
- **Saw:** at a terminal, `SYMBOL PEN 0.01` was answered with `SYMBOL PEN 0.01`. Input and output looked the same, the
  owner did not know he had created a stock, and `BUY 1 1 PEN 10 10.00` read as "magic number gibberish". The guide
  showed sessions in colour; the program itself did not. He had already spent two sessions of tokens on rebuilds.
- **Why:** the output was designed only for the program that reads it (the gateway), never for the person at the
  keyboard, and I never sat a session the way he would, cold, reading only what the screen said.
- **Fix:** at a terminal the engine now prints each event in bold and colour with a dimmed line under it saying what
  it means and what each field is; through a pipe the bytes are unchanged (proved on 2.35 million lines). The guide
  explains every line of every session and names each field. The checker tests the terminal output.
- **Rule:** wherever a command line prints, the output must be clear to read: tell input from output at a glance, say
  what happened in words. Before shipping anything a person types into, use it cold, as they will.

### 5 Dec 2026 · OrderBook · An independent reader found what three passes of mine had not
- **Saw:** a reviewer who had not written the code found a benchmark that reported price levels as "orders resting",
  a trade count that included cancels, comments that said "three pointer writes" where the code does five, "tens of
  thousands of orders" where there are 26,300, and a dozen files that used a standard header without including it.
- **Why:** I reread my own work expecting it to be right. Tests passing told me the code ran, not that every
  sentence about it was true.
- **Rule:** before anything goes to the owner, someone who did not write it reads every file, with the brief "report
  what is false". Count what a comment counts. A sentence about code is a claim, and gets checked like one.
