# *Parser;

Makes any PDF readable, code especially.

```
parser book.pdf
```

## Why

Keeps the reader focused on their learning, not the heinous typographical choices of the author, which doesn't keep up with the beauty and power of programming tools, or custom themes.

## How

It reads every character on every page with its font, size and colour. Blue or typewriter text is code; the rest is prose. Lines are put back together as paragraphs, headings, lists and code blocks. The code is spaced properly by clang-format and coloured the way VS Code colours it. Then each page is set again, one new page for each old one, so page 33 is still page 33.

You get a light and a dark edition, each as a PDF, an HTML page and Markdown, in a folder named after the book, wherever you ran `parser`. Every code example is also saved as its own `.cpp` file, and the tag under it opens it.

## Setup

```
bash install
```

## Usage

```
parser book.pdf

  -fontSize PT     Text size (default: 11)
  -lineHeight N    Line spacing (default: 1.5)
  -ask on|off      Ask AI button under each example (default: on)
  -o FOLDER        Save somewhere else
```

Writes light and dark `.pdf` `.html` `.md` to `./<book>/`. `parser -h` shows this.

Each example has three buttons: VS Code and CLion open its `.cpp`; Ask AI opens Claude with the example and the book's name, ready to explain it.

© PARADOXICA Ltd.
