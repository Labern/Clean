#!/usr/bin/env python3
"""Builds the guide and the drills page from the real source files.

    python3 guide/build.py

content.html is the text of the guide. Wherever it needs a listing or a number it
says so with a marker, and this script fills the marker from the engine itself, so
the guide can never quote code that is not the code.

    {{code engine/src/price_level.cpp}}    a highlighted listing
    {{lines 1}}  {{code_lines total}}       line counts per session or in total
    {{steps}}                               the 23-step writing order
    {{layout}}                              the two Order layouts, byte by byte
"""

from __future__ import annotations

import html
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
from steps import STEPS, SESSIONS   # noqa: E402
from notes import NOTES             # noqa: E402

KEYWORDS = set("""alignof auto bool break case catch char class const constexpr continue default delete do double
else enum explicit extern false float for friend if inline int long namespace new noexcept nullptr operator private
protected public return short signed sizeof static static_assert static_cast struct switch template this throw true
try typedef typename union unsigned using virtual void volatile while""".split())
TOKEN = re.compile(r"""(?P<comment>//[^\n]*|/\*.*?\*/)|(?P<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')
|(?P<pre>^[ \t]*\#[^\n]*)|(?P<number>\b\d[\d']*(?:\.\d+)?\b)|(?P<word>[A-Za-z_]\w*)""", re.S | re.M | re.X)


def highlight(source: str) -> str:
    out, at = [], 0
    for match in TOKEN.finditer(source):
        out.append(html.escape(source[at:match.start()]))
        text, kind = html.escape(match.group()), match.lastgroup
        if kind == "word":
            if match.group() in KEYWORDS:
                kind = "kw"
            elif match.group()[0].isupper() or match.group() in ("std", "ob"):
                kind = "ty"
            else:
                kind = None
        out.append(f'<span class="{kind}">{text}</span>' if kind else text)
        at = match.end()
    out.append(html.escape(source[at:]))
    return "".join(out)


def count(path: Path) -> tuple[int, int]:
    """(all lines, lines of code: not blank, not only a comment)."""
    lines = path.read_text().splitlines()
    return len(lines), sum(1 for line in lines if line.strip() and not line.strip().startswith("//"))


def listing(relative: str, open_: bool = False, title: str | None = None) -> str:
    path = ROOT / relative
    source = path.read_text().rstrip("\n")
    total, code = count(path)
    numbers = "\n".join(str(i) for i in range(1, total + 1))
    name = title or relative
    return (f'<details class="listing"{" open" if open_ else ""}><summary><b>{name}</b>'
            f'<span>{total} lines · {code} of code</span></summary>'
            f'<div class="code"><button class="copy" type="button">Copy</button>'
            f'<pre class="nums">{numbers}</pre><pre class="src"><code>{highlight(source)}</code></pre></div></details>')


def snippet(text: str) -> str:
    return f'<div class="code small"><pre class="src"><code>{highlight(text.strip(chr(10)))}</code></pre></div>'


def path_of(step_file: str) -> str:
    return "engine/" + step_file


def session_counts() -> dict:
    counts = {}
    for number in SESSIONS:
        files = [s for s in STEPS if s["session"] == number]
        totals = [count(ROOT / path_of(s["file"])) for s in files]
        counts[number] = (len(files), sum(t for t, _ in totals), sum(c for _, c in totals))
    counts["total"] = tuple(sum(v[i] for v in counts.values()) for i in range(3))
    return counts


def resolve(source: str, start: str, end: str | None, where: str) -> tuple[int, int]:
    """The first and last line of the piece of `source` a note is about."""
    at = source.find(start)
    if at < 0:
        raise SystemExit(f"{where}: note start not found: {start!r}")
    stop = at + len(start) - 1
    if end is not None:
        found = source.find(end, at)
        if found < 0:
            raise SystemExit(f"{where}: note end not found after {start!r}: {end!r}")
        stop = found + len(end) - 1
    return source.count("\n", 0, at) + 1, source.count("\n", 0, stop) + 1


def pane(relative: str, shown_as: str, ranges: list[tuple[int, int]]) -> str:
    """The code panel: one element per line, each knowing which note it belongs to."""
    path = ROOT / relative
    total, code = count(path)
    owner = {}
    for index, (first, last) in enumerate(ranges):
        for line in range(first, last + 1):
            owner.setdefault(line, index)
    rows = []
    for number, line in enumerate(highlight(path.read_text().rstrip("\n")).split("\n"), 1):
        note = f' data-n="{owner[number]}"' if number in owner else ""
        rows.append(f'<div class="l" data-l="{number}"{note}><i>{number}</i><code>{line or " "}</code></div>')
    return (f'<div class="pane"><header><b>{shown_as}</b><span>{total} lines · {code} of code</span>'
            f'<button type="button">Copy</button></header><div class="lines">{"".join(rows)}</div></div>')


def steps_html() -> str:
    parts, number = [], 0
    for session, (name, blurb) in SESSIONS.items():
        files, total, code = session_counts()[session]
        parts.append(f'<h3 class="session" id="session{session}">Session {session}: {name}'
                     f'<span>{files} files · {total:,} lines · {code:,} of code</span></h3><p>{blurb}</p>')
        for step in (s for s in STEPS if s["session"] == session):
            number += 1
            relative = path_of(step["file"])
            source = (ROOT / relative).read_text()
            name = step["file"].split("/")[-1]
            notes, ranges = [], []
            for index, (start, end, title, text) in enumerate(NOTES.get(step["file"], [])):
                first, last = resolve(source, start, end, step["file"])
                ranges.append((first, last))
                at = f"line {first}" if first == last else f"lines {first} to {last}"
                notes.append(f'<div class="note" data-i="{index}" data-a="{first}" data-b="{last}">'
                             f'<h6>{title}</h6><p>{text}</p><span class="at">{at}</span></div>')
            choices = "".join(f"<li>{c}</li>" for c in step.get("choices", []))
            parts.append(
                f'<article class="step" id="step{number}" data-step="{number}">'
                f'<header><label class="tick" title="Tick when your version passes"><input type="checkbox" data-step="{number}"><i></i></label>'
                f'<span class="n">{number:02}</span><h4>{name}</h4><em>{step["title"]}</em>'
                f'<button class="open" type="button">Walk through</button></header>'
                f'<div class="tour"><div class="notes"><p class="why">{step["why"]}</p>'
                + "".join(notes)
                + (f'<h5>Choices made here, and what the others cost</h5><ul>{choices}</ul>' if choices else "")
                + (f'<p class="learn"><b>You practise</b> {step["learn"]}</p>' if step.get("learn") else "")
                + (f'<p class="runs"><b>Then run</b> <code>python3 check.py</code>. {step["runs"]}</p>' if step.get("runs") else "")
                + '</div>' + pane(relative, "mine/" + step["file"], ranges) + '</div></article>')
    return "\n".join(parts)


def layout_html() -> str:
    """Two rows of byte cells: Order as written, and the same members in a careless order."""
    def row(members: list[tuple[str, int]], label: str) -> str:
        cells, offset = [], 0
        for name, size in members:
            pad = (-offset) % size
            if pad:
                cells.append(f'<i class="pad" style="flex:{pad}" title="{pad} bytes of padding"></i>')
                offset += pad
            cells.append(f'<i style="flex:{size}" title="{name}: {size} bytes at offset {offset}"><b>{name}</b><u>{size}</u></i>')
            offset += size
        tail = (-offset) % 8
        if tail:
            cells.append(f'<i class="pad" style="flex:{tail}" title="{tail} bytes of padding"></i>')
            offset += tail
        return f'<div class="bytes"><span>{label}<b>{offset} bytes</b></span><div>{"".join(cells)}</div></div>'
    good = [("id", 8), ("price", 8), ("level", 8), ("prev", 8), ("next", 8), ("remaining", 4), ("account", 4), ("side", 1)]
    bad = [("side", 1), ("id", 8), ("remaining", 4), ("price", 8), ("account", 4), ("level", 8), ("prev", 8), ("next", 8)]
    return row(good, "Widest first") + row(bad, "Careless order")


def fill(text: str) -> str:
    counts = session_counts()
    tests = sorted((ROOT / "engine" / "tests").glob("*"))
    test_lines = sum(count(t)[0] for t in tests)
    replacements = {
        "steps": steps_html, "layout": layout_html,
        "test_lines": lambda: f"{test_lines:,}", "test_files": lambda: str(len([t for t in tests if t.name.startswith('test_')])),
    }

    def one(match: re.Match) -> str:
        words = match.group(1).split()
        key, arguments = words[0], words[1:]
        if key == "code":
            return listing(arguments[0], open_="open" in arguments)
        if key in ("files", "lines", "code_lines"):
            which = arguments[0]
            value = counts["total" if which == "total" else int(which)][("files", "lines", "code_lines").index(key)]
            return f"{value:,}"
        if key in replacements:
            return replacements[key]()
        raise KeyError(match.group(0))

    text = re.sub(r"\{\{include ([^}]+)\}\}", lambda m: (HERE / m.group(1).strip()).read_text(), text)
    text = re.sub(r"\{\{([^}]+)\}\}", one, text)
    # <pre class="cpp">...</pre> in the content is highlighted too
    return re.sub(r'<pre class="cpp">(.*?)</pre>', lambda m: snippet(html.unescape(m.group(1))), text, flags=re.S)


def drills() -> list[dict]:
    found = []
    for path in sorted((ROOT / "drills").glob("*.cpp")):
        lines = path.read_text().rstrip("\n").splitlines()
        head = [line[2:].strip() for line in lines if line.startswith("//")][: next(
            (i for i, line in enumerate(lines) if not line.startswith("//")), 0)]
        body = "\n".join(lines[len(head):]).strip("\n")
        found.append({"file": path.name, "title": head[0] if head else path.stem, "notes": head[1:], "code": body})
    return found


def main() -> None:
    shell = (HERE / "shell.html").read_text()
    content = fill((HERE / "content.html").read_text())
    nav = "".join(f'<a href="#{i}">{html.escape(re.sub("<[^>]+>", "", t))}</a>'
                  for i, t in re.findall(r'<section id="([^"]+)"[^>]*>\s*<h2>(.*?)</h2>', content, re.S))
    page = shell.replace("<!--NAV-->", nav).replace("<!--CONTENT-->", content)
    (HERE / "index.html").write_text(page)

    drill_shell = (HERE / "drills-shell.html").read_text()
    (ROOT / "drills" / "index.html").write_text(
        drill_shell.replace("/*DRILLS*/[]", json.dumps(drills()).replace("</", "<\\/")))
    counts = session_counts()
    print(f"guide/index.html: {len(page) // 1024} KB, {counts['total'][0]} files, {counts['total'][1]} lines, "
          f"{counts['total'][2]} of code; {len(drills())} drills")


if __name__ == "__main__":
    main()
