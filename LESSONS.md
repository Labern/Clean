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

### 7 Dec 2026 · cpp-read · Style added that nobody asked for
- **Saw:** the owner: "I didn't tell you to add any purple or other colours", then "OrderBook's pdfs are superior in every
  way ... the style introduces elements I didn't ask for".
- **Why:** the short and medium guides were given a new look (purple glow, coloured pills, gradients) when a look he
  already approves of existed in this repository: the OrderBook guide.
- **Fix:** the long guide was built in the OrderBook look. Short and medium kept at his request.
- **Rule:** before designing anything for him, find the nearest thing of his that he already likes and match it. Add no
  colour or ornament he did not ask for.

### 7 Dec 2026 · cpp-read · "Make the HTML the size I asked for"
- **Saw:** he asked for type at 150%; the page was 150% on wide screens and smaller on phone-width screens.
- **Why:** a phone-only rule was added to reduce the size, on a guess that 150% would be too big there.
- **Fix:** removed. One size everywhere.
- **Rule:** an instruction with a number in it is applied everywhere unless he says where it does not apply.

### 7 Dec 2026 · cpp-read · PDF pages with white edges, and seams in shaded boxes
- **Saw:** white page margins round a black page; faint grid lines inside boxes that had a gradient background.
- **Why:** Chrome does not paint the page margin when printing to PDF, and it cuts gradients into tiles where a box
  crosses a page.
- **Fix:** a full-page black rectangle merged under every page; flat colours in place of gradients. Checked in two PDF
  renderers.
- **Rule:** look at the PDF in more than one renderer before sending it (rule 1), and use flat fills in print.

### 7 Dec 2026 · cpp-read · Builder script silently not replaced
- **Saw:** a rewritten build script failed with a syntax error, and the next command ran the old script without saying so.
- **Why:** the new script was written from inside another script, and its triple-quoted text ended the outer one early.
- **Fix:** write the file directly, then splice.
- **Rule:** after replacing a script, check it is the new one that ran (rule 10: check the delivery, not the send).

### 7 Dec 2026 · WhereWasI · `CreateMutexW` "unresolved import"
- **Saw:** the Windows build failed: `unresolved import windows_sys::Win32::System::Threading::CreateMutexW`.
- **Why:** in `windows-sys` a function only exists when every type in its signature is enabled. `CreateMutexW` takes
  `SECURITY_ATTRIBUTES`, which lives behind the `Win32_Security` feature.
- **Fix:** added `Win32_Security` to the crate's features.
- **Rule:** when a `windows-sys` import is unresolved, enable the features for the types in its signature, not only
  the module it is listed under.

### 7 Dec 2026 · WhereWasI · Could not create its own repo
- **Saw:** creating `Labern/whereWasI` from the cloud session failed. Public repos are refused outright; private ones
  came back "Resource not accessible by integration".
- **Why:** the session's GitHub access can push to repos attached to it but cannot create repos on the account.
- **Fix:** the owner said to put it inside Clean (`whereWasI/`).
- **Rule:** before building something "to publish", check where it can be pushed, and say so at the start, not after
  the build.

### 7 Dec 2026 · WhereWasI · Windows app could not be run in the cloud container
- **Saw:** Wine 9.0 aborts on start (`free(): invalid pointer`) even for `wineboot`, with any prefix.
- **Why:** Wine does not run in this container; the cause is not confirmed (rule 9).
- **Fix:** none here. Pure logic is unit-tested with `cargo test`; the first real run of the exe is on a Windows PC,
  and the app writes `log.txt` so that run can be read back.
- **Rule:** say plainly which parts are untested, and build in a log for the first real run.


### 7 Dec 2026 · WhereWasI · CI test window "never appeared"
- **Saw:** the first real-Windows run passed every install check, then failed with `subject window never appeared`.
- **Why:** the test opened its WinForms window from `powershell -WindowStyle Hidden`. Windows hands the parent's
  hide flag to the first window the child shows, so the test window was created hidden. A test bug, not an app bug.
- **Fix:** the test window is now a tiny compiled exe started normally.
- **Rule:** never launch a window you need to see through a hidden launcher; and when a test fails, first check
  whether the test or the product is at fault before changing the product (rule 9).

### 7 Dec 2026 · WhereWasI · CI test still could not find its window
- **Saw:** after the previous fix the test still reported `subject window never appeared`.
- **Why:** PowerShell turns `$null` into an empty string when it is passed to a .NET `string` parameter, so
  `FindWindowW($null, title)` searched for windows whose class is "" and found none.
- **Fix:** pass `[NullString]::Value`. The test now prints diagnostics (session, interactive, open windows) if a
  window is still missing.
- **Rule:** in PowerShell P/Invoke, pass `[NullString]::Value` for a null string; and make a failing test print what it
  saw, so one run is enough to explain it (rule 9).

### 7 Dec 2026 · WhereWasI · Maximising right after reopening was undone
- **Saw:** CI: `FAIL maximised restored`. Log: `moved itself, re-applying` 3 s after the restore.
- **Why:** after restoring a window, WhereWasI re-checked it for 3 s and put it back if it had moved, assuming the app
  had moved itself. The user maximising it in that time looked the same, so it was undone.
- **Fix:** a change between maximised, normal and minimised during the check is treated as the user and left alone;
  the check window is now 2 s.
- **Rule:** anything that "corrects" a window must be able to tell the user's action from the app's, and when it
  can't, the user wins.

### 7 Dec 2026 · WhereWasI · "Doesn't work. At all": it restored the frame, not the contents
- **Saw:** tester had the Microsoft Store open on ChatGPT's page; it reopened in the right place, on the home page.
  The owner: the app must open everything exactly as it was, contents included.
- **Why:** v0.1 restored only window position and size. "Exactly as it was" was heard as geometry, when the owner
  meant what was on screen.
- **Fix:** v0.2 adds content restore where Windows or the app allows it (browsers' tabs, Office documents, Explorer
  folders) and says plainly which apps cannot be restored from outside.
- **Rule:** when the owner says "exactly as it was", that means what the person sees, not the window frame. Confirm
  the observable result with a concrete example before building.

### 7 Dec 2026 · make-pdf · Fine print that never reached the page
- **Saw:** three notes saying "Not run here" and "An example. It is not in your repository" were written in the
  guide's text and missing from the PDF. The build reported no problem.
- **Why:** the builder read a note's text from the line after the instruction. The text was on the same line, so
  it was thrown away without a word.
- **Fix:** the instruction takes its text from either place, and any instruction left with no text now stops the build.
- **Rule:** 7, and a new habit for every builder: words that were written either reach the page or stop the build.
  Nothing is dropped silently. Found only by reading the pages (rule 1).

### 7 Dec 2026 · make-pdf · A listing cut in two, and a page holding one line
- **Saw:** a 12-line file split across two pages; later, a page whose only content was "Sources: 2, 6, 7, 10".
- **Why:** nothing told Chrome to keep a short listing whole, or to keep a closing line with the block above it.
- **Fix:** a listing of 60 lines or fewer is never split; the sources line stays with what precedes it; the build
  now lists any page left nearly empty.
- **Rule:** 1. Look at every page of a PDF before sending it, and turn each thing seen into a check the build runs.


### 7 Dec 2026 · WhereWasI · Explorer navigate failed: "A null reference pointer was passed to the stub"
- **Saw:** CI read the closed folder correctly, then `IWebBrowser2::Navigate2` failed with 0x800706F4 and the window
  stayed on Home.
- **Why:** optional arguments were passed as `None` (null). File Explorer is another process, and COM's marshalling
  refuses null pointers for those `VARIANT*` parameters.
- **Fix:** pass empty `VARIANT`s for every optional argument.
- **Rule:** across processes, a COM "optional" pointer still has to point at something. CI against the real app
  found it; reading the signature did not.

### 8 Dec 2026 · cpp-read · `!=` shown as a not-equals sign in the short and medium guides
- **Saw:** the owner: "You also made many mistakes like replacing != with the not equals symbol. Not acceptable."
- **Why:** the text was right (`!=` in the HTML and in the PDF's text layer). The code face was JetBrains Mono, which draws
  `!=`, `<=`, `>=` and `->` as single joined shapes (ligatures) unless told not to. Nobody looked closely at a rendered `!=`.
- **Fix:** the new short guide sets code in Menlo / DejaVu Sans Mono, and the page now has
  `code,pre{font-variant-ligatures:none;font-feature-settings:"liga" 0,"calt" 0}` for every tab. `build_short2.py` stops
  the build if a not-equals, arrow or similar character is in its output. The medium PDF still has the joined shapes:
  it has not been rebuilt.
- **Rule:** code is never set in a face with ligatures switched on. Before sending, look at a rendered `!=` and `->`.

### 8 Dec 2026 · cpp-read · A part-number token swallowed `[[nodiscard]]`
- **Saw:** the build stopped with `KeyError: 'nodiscard'`.
- **Why:** part references are written `[[key]]` and replaced by the part's number. C++ attributes use the same brackets.
- **Fix:** only keys that are real parts are replaced; anything else is left as written.
- **Rule:** a markup token must not be valid text in the language the guide is about. Check before choosing one.

### 8 Dec 2026 · cpp-read · Line numbers typed into notes were wrong
- **Saw:** notes said "line 49", "line 27"; the listings had those lines elsewhere (the build line shifts everything by one).
- **Why:** the numbers were written by hand before the listing was final.
- **Fix:** notes no longer state line numbers in prose; the builder prints each note's lines itself from the tags.
- **Rule:** never type a line number. Let the build work it out, or say where the line is in words.

### 21 Dec 2026 · VISUALISER · Wine does run in the cloud container: `TMPDIR` was the cause
- **Saw:** the same abort as on 7 Dec (`free(): invalid pointer`, even for `wineboot`). It went with `env -u TMPDIR`.
- **Why:** Ubuntu's Wine 9.0 frees the string it reads from `TMPDIR` (a debugger showed `free()` handed an address
  inside the environment). Cloud sessions set `TMPDIR`; a plain machine does not, so it never shows there.
- **Fix:** `unset TMPDIR` before Wine. Also `LC_ALL=C.UTF-8` (names outside ASCII), `WINEDEBUG=-all,warn+seh` to read
  what a program sends to the debugger, `wineserver -w` between steps that each use their own `xvfb-run`, and
  `wine32:i386` for 32-bit tools such as Inno Setup. `tools/windows-check.sh` in `Labern/afterglow` does all of it.
- **Rule:** a Windows build can be run and tested in a cloud session. "Cannot be tested here" needs the cause found first.

### 21 Dec 2026 · VISUALISER · On Windows a user called Zoë lost every config and setting
- **Saw:** run from a folder, or by a user, named outside ASCII, the self-test fell from 113 checks to 76 and the
  settings went into a folder with a garbled name. Found only by running it that way; every earlier run was in ASCII.
- **Why:** the program keeps paths as UTF-8 in `std::string`, and Windows reads such a path in the system's code page.
- **Fix:** a manifest that sets the program's code page to UTF-8 (`activeCodePage`), carried as a resource. No code changed.
- **Rule:** every Windows program gets that manifest, and is tested once from a folder and a profile named outside ASCII.

### 21 Dec 2026 · paradoxica-hub · Download links that only the page's script made real
- **Saw:** the page's own links named `Visualiser-Windows.zip` and `Visualiser-Linux.tar.gz`, which were never on
  the server (404). The script swapped in the real names, so every check with a browser passed.
- **Why:** the links were written before the files had names, and nothing looked at the page with scripts off.
- **Fix:** `bin/visualiser-release` writes the real file names into the page's links each time it publishes.
- **Rule:** a link must be right in the HTML itself. Check a download with scripts off as well as on, by checksum.

### 21 Dec 2026 · VISUALISER · A release test that passed an installer with no config library
- **Saw:** `tools/release.sh` scored the installed program 113 out of 113 with the `configs` line taken out of the
  installer on purpose. Without that deliberate break the fault would have shipped inside the test.
- **Why:** the program takes `configs` from the folder it is started in when none is beside it, and the test
  started it from the repo, which holds the source's. A missing library also still reports "0 failed", with fewer checks.
- **Fix:** every packaged program is started from a folder that holds nothing of its own, and its count of checks
  must equal the built program's (76 is not 113).
- **Rule:** make a new check fail on purpose before trusting it. A test that has only ever passed proves nothing.
