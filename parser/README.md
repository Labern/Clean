# Parser

Re-sets an ugly programming book as a beautiful one.

```
parser book.pdf
```

Every page of the book becomes one page of the new edition, so page 33 is still page 33 and you can read the
printed book and the new one side by side. What changes:

- **Typography:** DM Sans, justified, 1.5 line height; chapter openers laid out properly.
- **Code that reads like VS Code:** line numbers, GitHub Light / Dark colours by role, coloured bracket pairs,
  rounded panels, inline code on small tags.
- **Spacing fixed** by clang-format: `for (int i = 0; i != v.size(); ++i)`, never `i=0`.
- **Every example is its own `.cpp` file**, opened from the tag under its panel.
- **Editions:** Light and Dark, each as a PDF and a phone-friendly HTML page (Go to page, Code only), plus Markdown.

Output goes to iCloud Drive, so it's on the iPhone and iPad as soon as it's written:

```
Parser/
  <book>/
    light/  <book>.pdf  <book>.html  <book>.md
    dark/   <book>.pdf  <book>.html  <book>.md
    code/   p034-1.cpp …
```

## Setup (once)

```
./install
```

## Flags

| Flag | What it does |
|---|---|
| `-o, --out FOLDER` | write somewhere else |
| `-p, --pages 30-40` | only some pages (good for a quick look) |
| `-e, --editions light,dark,emc` | choose the editions |
| `--emc EMC.pdf` | add the Effective Modern C++ style, using the fonts from your own copy |
| `--no-html` | PDFs only |
| `--open` | open the folder when done |
| `--email you@example.com` | send the finished PDFs and HTML pages to yourself with Mail, to read anywhere |
| `--detect colour\|font` | how code is recognised (default: blue text or a typewriter font) |

## How it works

PyMuPDF reads every character with its font, size and colour; code is the blue or typewriter text. Lines are
rebuilt into paragraphs, headings and code blocks, code goes through clang-format and Pygments, and each page is
typeset again with MuPDF's HTML engine. Rounded panels and tags are drawn behind the text afterwards.

Fonts: DM Sans (SIL Open Font License) and DejaVu Sans Mono (free licence), both in `fonts/` with their licences.

© PARADOXICA Ltd.
