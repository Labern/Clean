---
name: make-pdf
description: Make a guide PDF for Londaro (Labern) that explains a topic, an article or a piece of code, in the OrderBook look, to the standard of "C++, read" and "Loops, read". Use when he asks for a guide, a PDF that explains something, or something "in the same style" as an earlier guide.
---

# make-pdf

A guide made with this skill has three properties. It looks like the OrderBook guide. Every listing in it was
compiled or run, or says plainly that it was not. Every statement about the world names its source.

The first two are done by a script. The third is done by you, and the script refuses to build until you have done it.

## Who does what

- **You write two files**: `guide.txt` (the words, in the markup in [reference/markup.md](reference/markup.md)) and
  `sources.tsv` (key, title, address, separated by tabs).
- **`scripts/build.py` does the rest**: the look, the fonts, the logo, the cover, the contents, the numbering, compiling
  and running listings, the checks, the PDF.
- **Never write HTML or CSS for a guide. Never change the look.** White on black, DM Sans, a white rule under each
  heading, colour only inside code. He approved this look and has rejected others. See the first rule in
  [reference/rules.md](reference/rules.md).

## The steps, in order

1. **Read the rules.** [reference/rules.md](reference/rules.md), all of it, and `LESSONS.md` at the root of the Clean
   repository if you are working there. They are short. They are his words.

2. **Read the worked example.** `example/guide.txt` and the PDF it builds (`python3 scripts/build.py example`).
   A new guide reads like that. When unsure how to write a part, open the example and match it.

3. **Gather before you write.** Open every source yourself and read it whole: the article, the documentation, the
   code. Nothing about the world goes in from memory. Each fact you plan to use gets a line in `sources.tsv`.
   If two sources disagree, read further until you know which is current, and say so in the guide.

4. **Find what is his.** The guide is for one reader. Its examples come from his work: his repositories, his
   projects, his cats (Misato, Pen Pen, Ranni, Big Man), his cars (the Tesla is a 2019 Model S Performance; the
   BMW is an E92), his lap times, his exchange. Read the repository and what is known about him before writing.
   Never ask him what he is making. Never invent a detail about his things: if you have not seen it, leave it out.

5. **Plan the parts.** Each part builds only on the parts before it. If the scope is open ("the whole of X"),
   show him the list of parts and their order first, and wait. If the scope is given ("explain this article"),
   go straight on.

6. **Write `guide.txt`.** Copy `example/` to a new folder and replace the words. Every part: the idea in English
   first, then the listing or the line he types, then line by line, then what to watch for, then where it fits
   in his work. End every section with `@sources` and the keys that back it.

7. **Run the checks until they pass.** `python3 scripts/build.py <folder> check`
   - A `PROBLEM` line stops the build. Fix each one. Do not work around a check.
   - A `CHECK THIS` line is a question. Answer every one: fix it, or be able to say why it stands.
   - A listing that cannot be run here is marked `norun` and followed by `@fine` saying how it was checked.
     "Not run" is acceptable. Pretending is not.

8. **A second reader, who did not write it.** If you can start another agent, give it only `guide.txt`,
   `sources.tsv` and `reference/rules.md`, and ask it to do two things: try to refute each statement against
   the page named under its section, and list every place a rule is broken. Fix what it finds.
   If you cannot start another agent, do the same yourself, one section at a time, with the source open.
   Any statement the source does not support is cut or reworded to what the source says.

9. **Build, then look.** `python3 scripts/build.py <folder>`. Turn the PDF into pictures
   (`pdftoppm -r 70 -png <file>.pdf out/page`) and look at every page. Fix anything stranded, split or cramped by
   changing the words, never the look. Build and look again.

10. **Deliver.** In the Clean repository: the guide's folder goes on `master`; the PDF is copied to the same folder
    name on `gh-pages`, then `bin/publish-pages` puts it live; the link is added to the list at the top of the root `CLAUDE.md`. Check the live link
    returns the new file before saying it is live. Send him the PDF. End the reply with the live link and the code
    link, and nothing after them.
    If you are not working in the Clean repository, send him the PDF and say that it has not been published.

## The rules that matter most while writing

The full list is in [reference/rules.md](reference/rules.md). These are the ones a draft breaks first.

- **English before code.** Every word a listing uses is explained before the listing appears. Never teach through
  comments. Never use an idea that has not been explained.
- **Plain words.** No abbreviations he does not use himself. No jargon dressed up. Short paragraphs. Address him as "you".
- **His examples only.** Never `foo`, `Widget`, `Alice`. If no example of his fits, use plain numbers.
- **No invented facts.** No figure, date, version or behaviour that you did not read in a named source today.
- **Say only what the source says.** Do not turn "may" into "does", a preview into a release, or one case into a rule.
- **No motivational writing.** No praise, no summary of what he has just read, no closing thoughts.
- **Titles have no full stop.** No emojis anywhere. The company is "★★★★★ × PARADOX" or "PARADOXICA Ltd." and nothing shorter.
- **Code is laid out his way.** See the code section of the rules. Comments start with a capital letter.

## What the build needs

Python 3 with `playwright`, `pypdf`, `reportlab` and `pygments`; Google Chrome or Chromium; `qpdf` if present.
For C++ listings, `clang++`. If something is missing the build says which thing, in one line.

## What to tell him at the end

What the guide covers, in one or two sentences. Anything that could not be checked, and why. The links. No account
of the steps.
