#!/usr/bin/env python3
"""Builds the guide and the drills page from the real source files.

    python3 guide/build.py

content.html is the text of the guide. Wherever it needs a listing or a number it
says so with a marker, and this script fills the marker from the engine itself, so
the guide can never quote code that is not the code.

    {{code reference/src/price_level.cpp}}    a highlighted listing (add `keep` to print it in the short PDF too)
    {{lines 1}}  {{code_lines total}}       line counts per session or in total
    {{steps}}                               the writing order: the build file, then 23 files of C++
    {{growth}}                              when each line of the build file is added
    {{lineof path|text}}                    the line number of a piece of a source file
    {{linecount path}}                      how many lines a file has
    {{layout}}                              the two Order layouts, byte by byte
"""

from __future__ import annotations

import base64
import html
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
from steps import STEPS, SESSIONS, BUILD, GROWTH   # noqa: E402
from notes import NOTES             # noqa: E402
import highlight                    # noqa: E402

def is_cmake(path: Path) -> bool:
    return path.name == "CMakeLists.txt"


def count(path: Path) -> tuple[int, int]:
    """(all lines, lines of code: not blank, not only a comment)."""
    lines = path.read_text().splitlines()
    comment = "#" if is_cmake(path) else "//"
    return len(lines), sum(1 for line in lines if line.strip() and not line.strip().startswith(comment))


def listing(relative: str, open_: bool = False, title: str | None = None, keep: bool = False) -> str:
    path = ROOT / relative
    source = path.read_text().rstrip("\n")
    total, code = count(path)
    numbers = "\n".join(str(i) for i in range(1, total + 1))
    name = title or relative
    painted = highlight.cmake(source) if is_cmake(path) else highlight.cpp(source)
    return (f'<details class="listing{" keep" if keep else ""}"{" open" if open_ else ""}><summary><b>{name}</b>'
            f'<span>{total} lines · {code} of code</span></summary>'
            f'<div class="code"><button class="copy" type="button">Copy</button>'
            f'<pre class="nums">{numbers}</pre><pre class="src"><code>{painted}</code></pre></div></details>')


def snippet(text: str) -> str:
    return f'<div class="code small"><pre class="src"><code>{highlight.cpp(text.strip(chr(10)))}</code></pre></div>'


def path_of(step_file: str) -> str:
    return "reference/" + step_file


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
    paint = highlight.cmake if is_cmake(path) else highlight.cpp
    for number, line in enumerate(paint(path.read_text().rstrip("\n")).split("\n"), 1):
        note = f' data-n="{owner[number]}"' if number in owner else ""
        rows.append(f'<div class="l" data-l="{number}"{note}><i>{number}</i><code>{line or " "}</code></div>')
    return (f'<div class="pane"><header><b>{shown_as}</b><span>{total} lines · {code} of code</span>'
            f'<button type="button">Copy</button></header><div class="lines">{"".join(rows)}</div></div>')


def step_html(step: dict, number: int) -> str:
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
    grows = next((row["remind"] for row in GROWTH if row.get("after") == step["file"]), None)
    return (
        f'<article class="step" id="step{number}" data-step="{number}">'
        f'<header><label class="tick" title="Tick when your version passes"><input type="checkbox" data-step="{number}"><i></i></label>'
        f'<span class="n">{number:02}</span><h4>{name}</h4><em>{step["title"]}</em>'
        f'<button class="open" type="button">Walk through</button></header>'
        f'<div class="tour"><div class="notes"><p class="why">{step["why"]}</p>'
        + "".join(notes)
        + (f'<h5>Choices made here, and what the others cost</h5><ul>{choices}</ul>' if choices else "")
        + (f'<p class="learn"><b>You practise</b> {step["learn"]}</p>' if step.get("learn") else "")
        + (f'<p class="runs"><b>Build file</b> {grows} Then, inside your folder: '
           f'<code>cmake --build build</code>.</p>' if grows else "")
        + (f'<p class="runs"><b>Then run</b> <code>python3 check.py</code>. {step["runs"]}</p>' if step.get("runs") else "")
        + '</div>' + pane(relative, step["file"], ranges) + '</div></article>')


def steps_html() -> str:
    total, code = count(ROOT / path_of(BUILD["file"]))
    parts = [f'<h3 class="session" id="session0">Session 0: the build file'
             f'<span>1 file · {total} lines · {code} of them instructions</span></h3><p>{BUILD["blurb"]}</p>',
             step_html(BUILD, 0)]
    number = 0
    for session, (name, blurb) in SESSIONS.items():
        files, total, code = session_counts()[session]
        parts.append(f'<h3 class="session" id="session{session}">Session {session}: {name}'
                     f'<span>{files} files · {total:,} lines · {code:,} of code</span></h3><p>{blurb}</p>')
        for step in (s for s in STEPS if s["session"] == session):
            number += 1
            parts.append(step_html(step, number))
    return inline_code("\n".join(parts))


def growth_html() -> str:
    """The schedule for the build file: what to add, and when."""
    rows = "".join(f'<tr><td>{row["when"]}</td><td>{row["add"]}</td><td>{row["then"]}</td></tr>' for row in GROWTH)
    return ('<table class="growth"><tr><th>When you finish</th><th>Add to <code>CMakeLists.txt</code></th>'
            f'<th>What the build then gives you</th></tr>{rows}</table>')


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
    tests = sorted((ROOT / "reference" / "tests").glob("*"))
    test_lines = sum(count(t)[0] for t in tests)
    replacements = {
        "steps": steps_html, "layout": layout_html, "growth": growth_html,
        "build_lines": lambda: str(count(ROOT / "reference" / "CMakeLists.txt")[0]),
        "test_lines": lambda: f"{test_lines:,}", "test_files": lambda: str(len([t for t in tests if t.name.startswith('test_')])),
    }

    def one(match: re.Match) -> str:
        if match.group(1).startswith("lineof "):
            relative, text = match.group(1)[len("lineof "):].split("|", 1)
            source = (ROOT / relative).read_text()
            if text not in source:
                raise SystemExit(f"lineof: {text!r} is not in {relative}")
            return str(source.count("\n", 0, source.index(text)) + 1)
        words = match.group(1).split()
        if words[0] == "linecount":
            return str(count(ROOT / words[1])[0])
        key, arguments = words[0], words[1:]
        if key == "code":
            return listing(arguments[0], open_="open" in arguments, keep="keep" in arguments)
        if key in ("files", "lines", "code_lines"):
            which = arguments[0]
            value = counts["total" if which == "total" else int(which)][("files", "lines", "code_lines").index(key)]
            return f"{value:,}"
        if key in replacements:
            return replacements[key]()
        raise KeyError(match.group(0))

    text = re.sub(r"\{\{include ([^}]+)\}\}", lambda m: (HERE / m.group(1).strip()).read_text(), text)
    text = re.sub(r"\{\{([^}]+)\}\}", one, text)
    # every piece of code is highlighted: blocks, terminal sessions, and code in a sentence
    text = re.sub(r'<pre class="cpp">(.*?)</pre>', lambda m: snippet(html.unescape(m.group(1))), text, flags=re.S)
    for language, paint in (("make", highlight.make), ("cmake", highlight.cmake)):
        text = re.sub(rf'<pre class="{language}">(.*?)</pre>', lambda m: '<div class="code small"><pre class="src"><code>'
                      + paint(html.unescape(m.group(1)).strip(chr(10))) + '</code></pre></div>', text, flags=re.S)
    text = re.sub(r'<pre class="json">(.*?)</pre>', lambda m: '<div class="code small"><pre class="src"><code>'
                  + highlight.json(html.unescape(m.group(1)).strip(chr(10))) + '</code></pre></div>', text, flags=re.S)
    text = re.sub(r'(<div class="term-out">)(.*?)(</div>)',
                  lambda m: m.group(1) + highlight.shell_fragment(m.group(2)) + m.group(3), text, flags=re.S)
    return inline_code(text)


def inline_code(text: str) -> str:
    """<code>std::map</code> inside a sentence gets the same colours as a listing."""
    def one(match: re.Match) -> str:
        inner = match.group(1)
        if "<" in inner:
            return match.group(0)
        painted = highlight.inline(html.unescape(inner))
        return f"<code>{painted}</code>"
    return re.sub(r"<code>([^<]*(?:<(?!/code>)[^<]*)*)</code>", one, text)


def drills() -> list[dict]:
    found = []
    for path in sorted((ROOT / "drills").glob("*.cpp")):
        lines = path.read_text().rstrip("\n").splitlines()
        head = [line[2:].strip() for line in lines if line.startswith("//")][: next(
            (i for i, line in enumerate(lines) if not line.startswith("//")), 0)]
        body = "\n".join(lines[len(head):]).strip("\n")
        found.append({"file": path.name, "title": head[0] if head else path.stem, "notes": head[1:],
                      "code": body, "tokens": highlight.tokens(body)})
    return found


def main() -> None:
    font = base64.b64encode((HERE / "fonts" / "dm-sans.woff2").read_bytes()).decode()
    face = ('@font-face{font-family:"DM Sans";font-weight:100 1000;font-display:block;'
            f'src:url(data:font/woff2;base64,{font}) format("woff2")}}')
    shell = (HERE / "shell.html").read_text().replace("/*FONT*/", face)
    content = fill((HERE / "content.html").read_text())
    nav = "".join(f'<a href="#{i}">{html.escape(re.sub("<[^>]+>", "", t))}</a>'
                  for i, t in re.findall(r'<section id="([^"]+)"[^>]*>\s*<h2>(.*?)</h2>', content, re.S))
    page = shell.replace("<!--NAV-->", nav).replace("<!--CONTENT-->", content)
    (HERE / "index.html").write_text(page)

    drill_shell = (HERE / "drills-shell.html").read_text().replace("/*FONT*/", face)
    (ROOT / "drills" / "index.html").write_text(
        drill_shell.replace("/*DRILLS*/[]", json.dumps(drills()).replace("</", "<\\/")))
    counts = session_counts()
    print(f"guide/index.html: {len(page) // 1024} KB, {counts['total'][0]} files, {counts['total'][1]} lines, "
          f"{counts['total'][2]} of code; {len(drills())} drills")


if __name__ == "__main__":
    main()
