# *Parser;

Turns an ugly programming book into a readable one.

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
parser book.pdf                       light and dark editions (.pdf .html .md) and every example as .cpp
parser book.pdf -fontSize 12          bigger text (points; default 11, 9 to 16 reads well)
parser book.pdf -lineHeight 1.7       more space between lines (default 1.5, 1.3 to 1.9 reads well)
parser help                           how to use it
```

## Flags

```
-fontSize 11      text size in points; code keeps its proportion
-lineHeight 1.5   space between lines
-p 30-40          only these pages
-o FOLDER         write somewhere else
-e light,dark     choose the editions
--emc EMC.pdf     add the Effective Modern C++ style, using the fonts from your own copy
--email ADDRESS   send the finished editions to yourself
--open            open the folder when done
--no-html         PDFs only
--no-ask-ai       leave out the Ask AI button under each example
```

Each example has three buttons: VS Code and CLion open its `.cpp`; Ask AI opens Claude with the example and the book's name, ready to explain it.

© PARADOXICA Ltd.
