# The markup of guide.txt

Plain text, read line by line. `example/guide.txt` uses every instruction that matters.

## The top of the file

`key: value` lines, then one blank line. `title`, `lede` and `file` are required.

| Key | What it is |
| --- | --- |
| `title` | The title, in white. No full stop. |
| `tail` | The rest of the title, in grey. For "Loops, read" the title is `Loops` and the tail is `, read`. |
| `lede` | The paragraph under the title on the cover. |
| `file` | The PDF's name, without `.pdf`. |
| `footer` | The words at the foot of every page. Defaults to the title. |
| `what` | The opening paragraph of the "What this is" page. |
| `about` | A further paragraph on that page. May be repeated. |
| `how` | One numbered row under "How each part goes". May be repeated. |
| `fine` | Fine print on the "What this is" page. May be repeated. |
| `stat` | A figure on the cover: `9 | parts, each built on the ones before`. May be repeated. Use two or four. |
| `checked` | Fine print under the list of sources: what was run, with what, when. |
| `cwd` | The folder `@run` commands run in, relative to the guide's folder. |
| `acronyms` | Runs of capitals the reader uses himself, so the build stops asking about them. |

## Text

| You write | You get |
| --- | --- |
| `# Title` | A new part on a new page, numbered. |
| `> text` | The lede of a part: one larger paragraph straight under the title. |
| `## Title` | A section inside a part. |
| `### Title` | A smaller heading. |
| a line of text | A paragraph. A blank line ends it. |
| `- item` | A list. |
| `1. item` | Numbered rows, in the style of "How each part goes". |
| `` `code` ``, `**bold**`, `*italic*`, `[words](https://address)` | Inside any text. |

## Listings

```
@prog name language [options]
...the code...
@end
```

The build writes the listing to `code/`, compiles or runs it, and prints what it printed under the listing.
It can run `cpp`, `c`, `swift`, `python`, `ruby`, `js` and `sh`. Any other language must be marked `norun`.

Options: `norun` (shown, not run), `fragment` (part of a program, not run), `warns` (compiler warnings allowed),
`fails` (a non-zero exit is expected), `gxx23` (C++23 with g++), `threads`, `plain` (no colouring),
`show=Name.ext` (the name printed above it).

A listing marked `norun` or `fragment` must be followed at once by `@fine`, saying how it was checked.

To point at lines, end a line with two at-signs and a tag: `feed();   @@call`. The tag is removed before the code
is saved or compiled. One line may carry several: `@@heap+first`.

```
@note call
What that line is.
@note heap+delete
What those two lines are, taken together.
```

Notes refer to the listing straight before them and are set in a table: the lines on the left with their numbers,
the words on the right. The note's text goes on the lines after `@note`, never on the same line.

```
@file path/shown/above.md markdown
...the contents of a file the reader would create...
@end
```

A file is a listing that is never run. Tags and notes work the same way.

## Things he types, and things that were printed

```
@type
/goal every assertion passes, or stop after 15 turns
@end
```

A line he types into a program. Set under "You type". `@type In the terminal` changes the heading.

`@run node tests/run.mjs | tail -1` runs that command now, in the `cwd` folder, and prints what came out.
The build fails if the command fails. Use it for anything that can be proved by running it.

```
@report What the sanitizer said
...text copied exactly from a real run...
@end
```

For output that cannot be produced by the build. Copy it exactly. Never write it from memory.

## Tables, cards, lists of traps, fine print

```
@table
First heading | Second heading
a cell | another cell
@end
```

```
@card In Clean
One short paragraph.
@card With the Mac closed
One short paragraph.
```

Cards that follow one another sit side by side. Use two or three. The title has no full stop.
The card's text goes on the lines after `@card`.

```
@watch
- A mistake this part is known for.
- Another.
```

`@fine Text in small grey type.` For how something was checked, or what could not be.

`@fig` ... `@end` holds a drawing written as SVG. White and grey only.

## Sources

`sources.tsv` has one source per line: a short key, the title as it would be cited, the address. Tabs between them.

Every section, and the opening of every part, ends with one of:

- `@sources goal article` — the keys of the sources that back what was just said.
- `@sources own` — the section states only the reader's own facts, or plain reasoning from what came before.

The build stops if a section has neither, or names a key that is not in the file. It prints the numbers of the
sources under each section, and the full list on the last page.
