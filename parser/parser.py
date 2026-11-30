#!/usr/bin/env python3
"""
Parser: re-set an ugly programming book as a beautiful one.

    parser book.pdf

Each page of the book becomes one page of the new edition (page 33 is still page 33): real
typography, justified text, and code that reads like VS Code (line numbers, colour by role,
coloured bracket pairs, rounded panels), with spacing fixed by clang-format (i = 0, not i=0).
Light and Dark editions as PDF and phone-friendly HTML, plus Markdown, plus every example as
its own .cpp file that opens from the page.

Flags: -o/--out, -p/--pages, -e/--editions, --emc, --no-html, --open. See parser --help.
"""

import argparse
import base64
import collections
import html
import io
import os
import re
import shutil
import statistics
import subprocess
import urllib.parse

import pymupdf as fitz
from pygments.lexers import CppLexer
from pygments.token import Comment, Keyword, Name, Number, String, Token

MONO_HINTS = ["mono", "courier", "code", "consol", "typewriter", "menlo", "fixed"]

# "One Light" colours (the Atom/VS Code theme): purple keywords, blue functions,
# amber types, green strings, red variables, teal operators, grey comments
COLOURS = {"text": "#383A42", "background": "#F3F3F3"}
ROLE_COLOURS = {
    "keyword": "#A626A4", "type": "#C18401", "function": "#4078F2", "variable": "#E45649",
    "string": "#50A14F", "number": "#986801", "comment": "#A0A1A7", "operator": "#0184BC",
    "preprocessor": "#A626A4", "text": "#383A42",
}
EXTRA_KEYWORDS = {"export", "import", "module", "concept", "requires", "co_await", "co_yield",
                  "co_return", "consteval", "constinit", "final", "override"}
KNOWN_TYPES = {"string", "vector", "map", "list", "array", "set", "unordered_map", "pair", "tuple",
               "unique_ptr", "shared_ptr", "size_t", "string_view", "optional", "variant", "span",
               "ostream", "istream", "thread", "mutex", "function", "complex", "valarray"}


def colourise(text):
    """Split code into (piece, role) pairs, colouring names by their role like VS Code does."""
    tokens = [(t, v) for t, v in CppLexer(stripnl=False, ensurenl=True).get_tokens(text)]
    if tokens and tokens[-1][1] == "\n" and not text.endswith("\n"):
        tokens = tokens[:-1]
    solid = [i for i, (t, v) in enumerate(tokens) if v.strip()]
    following = {a: b for a, b in zip(solid, solid[1:])}
    after_next = {a: c for a, c in zip(solid, solid[2:])}
    before = {b: a for a, b in zip(solid, solid[1:])}
    out = []
    for i, (ttype, value) in enumerate(tokens):
        nxt = tokens[following[i]][1] if i in following else ""
        prev = tokens[before[i]][1] if i in before else ""
        if nxt == "<" and i in after_next and tokens[after_next[i]][1] == "<":
            nxt = "<<"  # the lexer splits << into two < signs
        if ttype in Comment.Preproc or ttype in Comment.PreprocFile:
            role = "string" if ttype in Comment.PreprocFile else "preprocessor"
        elif ttype in Comment:
            role = "comment"
        elif ttype in String:
            role = "string"
        elif ttype in Number:
            role = "number"
        elif ttype in Keyword.Type:
            role = "keyword"
        elif ttype in Keyword:
            role = "keyword"
        elif ttype in Name:
            if value in EXTRA_KEYWORDS:
                role = "keyword"
            elif nxt == "(" and prev not in (".", "->") or ttype in Name.Function:
                role = "function"
            elif prev in (".", "->") and nxt == "(":
                role = "function"
            elif (nxt in ("::", "<") or value in KNOWN_TYPES or value[:1].isupper()
                  or ttype in Name.Class
                  or prev in ("class", "struct", "enum", "typename", "module", "import", "namespace")):
                role = "type"
            else:
                role = "variable"
        elif ttype in Token.Operator:
            role = "operator"
        else:
            role = "text"
        out.append((value, role))
    return out



def hex_to_rgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) / 255 for i in (0, 2, 4))


def is_code_span(span, mode):
    colour = span["color"]
    r, g, b = (colour >> 16) & 255, (colour >> 8) & 255, colour & 255
    blue = b >= 100 and b > r + 50 and b > g + 30
    mono = any(hint in span["font"].lower() for hint in MONO_HINTS)
    if mode == "colour":
        return blue
    if mode == "font":
        return mono
    return blue or mono


def page_rows(page, mode):
    """Every line on the page, top to bottom, as a list of characters."""
    chars = []
    for block in page.get_text("rawdict")["blocks"]:
        for line in block.get("lines", []):
            for span in line["spans"]:
                code = is_code_span(span, mode) and span["size"] < 20  # huge chapter numbers are not code
                bold = "bold" in span["font"].lower() or bool(span["flags"] & 16)
                italic = ("italic" in span["font"].lower() or "oblique" in span["font"].lower()
                          or bool(span["flags"] & 2))
                for ch in span["chars"]:
                    x0, y0, x1, y1 = ch["bbox"]
                    chars.append({"c": ch["c"], "x0": x0, "y0": y0, "x1": x1, "y1": y1,
                                  "base": ch["origin"][1], "code": code,
                                  "size": span["size"], "bold": bold, "italic": italic})
    rows = collections.defaultdict(list)
    for ch in chars:
        rows[round(ch["base"])].append(ch)
    result = []
    for key in sorted(rows):
        row = sorted(rows[key], key=lambda c: c["x0"])
        visible = [c for c in row if c["c"].strip()]
        if not visible:
            continue
        code_share = sum(c["code"] for c in visible) / len(visible)
        result.append({"chars": row, "visible": visible, "is_code": code_share >= 0.8,
                       "base": row[0]["base"], "x0": visible[0]["x0"],
                       "size": statistics.median(c["size"] for c in visible),
                       "bold": sum(c["bold"] for c in visible) > len(visible) / 2})
    return result


def code_blocks(rows):
    """Group code lines into blocks, and split each line into runs (code, aligned comment)."""
    code_rows = [r for r in rows if r["is_code"]]
    if not code_rows:
        return []
    line_height = statistics.median(r["size"] for r in code_rows) * 1.25
    groups = [[code_rows[0]]]
    for row in code_rows[1:]:
        if row["base"] - groups[-1][-1]["base"] > line_height * 2.2:
            groups.append([row])
        else:
            groups[-1].append(row)

    blocks = []
    for group in groups:
        size = statistics.median(r["size"] for r in group)
        runs = []
        for row in group:
            run, previous_x1 = None, None
            for c in row["visible"]:
                if not c["code"]:
                    continue
                gap = None if previous_x1 is None else c["x0"] - previous_x1
                if gap is None or gap > size * 1.2:
                    run = {"x": c["x0"], "base": c["base"], "text": "", "x1": c["x1"]}
                    runs.append(run)
                elif gap > size * 0.15:
                    run["text"] += " " * max(1, round(gap / (size * 0.28)))  # spaces as printed
                run["text"] += c["c"]
                run["x1"] = c["x1"]
                previous_x1 = c["x1"]
        chars = [c for r in group for c in r["visible"] if c["code"]]
        blocks.append({"runs": runs, "size": size, "left": min(r["x"] for r in runs),
                       "rect": fitz.Rect(min(c["x0"] for c in chars), min(c["y0"] for c in chars),
                                         max(c["x1"] for c in chars), max(c["y1"] for c in chars)),
                       "first_base": group[0]["base"]})
    return blocks


def block_as_text(block):
    """Rebuild a code block as plain text lines with indentation."""
    unit = block["size"] * 0.55
    lines = collections.OrderedDict()
    previous = None
    for run in block["runs"]:
        key = round(run["base"])
        if previous is not None and key != previous and run["base"] - previous > block["size"] * 2:
            lines[key - 0.5] = ""  # keep the blank line between parts of a block
        if key not in lines:
            lines[key] = " " * round((run["x"] - block["left"]) / unit) + run["text"]
        else:
            lines[key] += "  " + run["text"]
        previous = key
    text_lines = list(lines.values())
    # Normalise indentation to steps of 4 spaces
    indents = sorted({len(t) - len(t.lstrip()) for t in text_lines if t.strip()})
    step = {n: i for i, n in enumerate(indents)}
    return "\n".join("    " * step[len(t) - len(t.lstrip())] + t.lstrip() if t.strip() else ""
                     for t in text_lines)



# ---------------------------------------------------------------- code formatting

CLANG_STYLE = ("{BasedOnStyle: LLVM, IndentWidth: 4, ColumnLimit: 64, BreakBeforeBraces: Allman, "
               "AllowShortFunctionsOnASingleLine: All, AllowShortBlocksOnASingleLine: Always, "
               "AlignTrailingComments: true, SpacesBeforeTrailingComments: 2, ReflowComments: true, "
               "PointerAlignment: Left, AccessModifierOffset: -4, "
               "AlwaysBreakTemplateDeclarations: Yes, SortIncludes: Never, KeepEmptyLinesAtTheStartOfBlocks: true}")


WRAP = 66  # characters that fit in a code panel beside the line numbers


def wrap_code(text, limit=WRAP):
    text = text.strip("\n")
    """Lines too long for the panel: a trailing comment continues on aligned // lines; code breaks with an indent."""
    out = []
    for line in text.split("\n"):
        while len(line) > limit:
            at = line.find("//")
            if at > 0 and at < limit - 12:
                head, comment = line[:at], line[at + 2:].strip()
                words, first, rest = comment.split(), "", []
                room = limit - at - 3
                for w in words:
                    if not rest and len(first) + len(w) + 1 <= room:
                        first = (first + " " + w).strip()
                    else:
                        rest.append(w)
                out.append(f"{head}// {first}")
                line = (" " * at + "// " + " ".join(rest)) if rest else ""
                if not rest:
                    break
                continue
            cut = line.rfind(" ", 0, limit)
            if cut <= len(line) - len(line.lstrip()) + 4:
                break
            indent = len(line) - len(line.lstrip()) + 8
            out.append(line[:cut].rstrip())
            line = " " * indent + line[cut:].strip()
        if line or not out or out[-1] != "":
            out.append(line)
    return "\n".join(out)


def format_code(text):
    """Proper spacing with clang-format (int x = 10, i != n, a << b); the original if it can't parse it."""
    try:
        result = subprocess.run(["clang-format", "--style=" + CLANG_STYLE, "--assume-filename=x.cpp"],
                                input=text, capture_output=True, text=True, timeout=20)
        if result.returncode == 0 and result.stdout.strip():
            # a fragment cut off at a page break can leave "}" and ";" on separate lines
            return wrap_code(re.sub(r"\}\n\s*;", "};", result.stdout.rstrip("\n")))
    except (OSError, subprocess.SubprocessError):
        pass
    return wrap_code(text)


# ---------------------------------------------------------------- fonts

EMC_FONTS = {  # role -> font name inside Effective Modern C++
    "serif": "MinionPro-Regular", "serif-i": "MinionPro-It", "serif-b": "MinionPro-Bold",
    "serif-bi": "MinionPro-SemiboldIt", "head": "MyriadPro-SemiboldCond",
    "emono": "UbuntuMono-Regular", "emono-b": "UbuntuMono-Bold",
}
FONT_FILES = {"sans": "DMSans-Regular.ttf", "sans-i": "DMSans-Italic.ttf", "sans-b": "DMSans-SemiBold.ttf",
              "sans-bi": "DMSans-SemiBoldItalic.ttf", "mono": "DejaVuSansMono.ttf",
              "mono-b": "DejaVuSansMono-Bold.ttf", "mono-i": "DejaVuSansMono-Oblique.ttf"}
FAMILIES = {"serif": "Minion", "head": "Myriad", "emono": "UbuntuMono", "sans": "DMSans", "mono": "Code"}


def load_fonts(emc_pdf, fonts_dir):
    """Font files as {role: bytes}: Minion, Myriad, Ubuntu Mono from your EMC++ copy; DM Sans and the code font from disk."""
    fonts = {}
    if emc_pdf and os.path.exists(emc_pdf):
        doc = fitz.open(emc_pdf)
        wanted = {name: role for role, name in EMC_FONTS.items()}
        for number in range(len(doc)):
            for xref, _ext, _type, basefont, _ref, _enc in doc.get_page_fonts(number):
                name = basefont.split("+")[-1]
                if name in wanted and wanted[name] not in fonts:
                    fonts[wanted[name]] = doc.extract_font(xref)[3]
            if len(fonts) == len(EMC_FONTS):
                break
    for role, filename in FONT_FILES.items():
        path = os.path.join(fonts_dir, filename)
        if os.path.exists(path):
            fonts[role] = open(path, "rb").read()
    return fonts


def font_face_css(fonts, inline):
    rules = []
    for role, data in fonts.items():
        base, _, style = role.partition("-")
        weight = "bold" if "b" in style else "normal"
        italic = "italic" if "i" in style else "normal"
        if inline:
            if base not in ("sans", "mono"):
                continue  # browsers can't use the fonts lifted from the PDF; they fall back to system fonts
            src = f"data:font/ttf;base64,{base64.b64encode(data).decode()}"
        else:
            src = role + ".font"
        rules.append(f'@font-face {{ font-family: {FAMILIES[base]}; src: url("{src}"); '
                     f"font-weight: {weight}; font-style: {italic}; }}")
    return "\n".join(rules)


# ---------------------------------------------------------------- themes

GITHUB_LIGHT = {"keyword": "#CF222E", "type": "#953800", "function": "#8250DF", "variable": "#1F2328",
                "string": "#0A3069", "number": "#0550AE", "comment": "#6E7781", "operator": "#CF222E",
                "preprocessor": "#CF222E", "text": "#1F2328", "lines": "#8C959F",
                "brackets": ["#0431FA", "#319331", "#7B3814"]}
GITHUB_DARK = {"keyword": "#FF7B72", "type": "#FFA657", "function": "#D2A8FF", "variable": "#E6EDF3",
               "string": "#A5D6FF", "number": "#79C0FF", "comment": "#8B949E", "operator": "#FF7B72",
               "preprocessor": "#FF7B72", "text": "#E6EDF3", "lines": "#6E7681",
               "brackets": ["#FFD700", "#DA70D6", "#179FFF"]}

THEMES = {
    "light": {
        "page": None, "text": "#24292F", "muted": "#8C959F", "heading": "#1F2328",
        "box": "#F6F8FA", "box_line": "#D8DEE4", "inline_bg": "#EFF1F3", "inline_text": "#1F2328",
        "pill": "#EAEEF2", "pill_text": "#57606A", "font": "sans", "code_font": "mono",
        "size": 10.5, "line_height": 1.5, "code_size": 9.6, "code_line_height": 1.55, "palette": GITHUB_LIGHT,
        "justify": True, "rounded": True,
    },
    "dark": {
        "page": "#0D1117", "text": "#D7DDE4", "muted": "#7D8590", "heading": "#F0F6FC",
        "box": "#161B22", "box_line": "#30363D", "inline_bg": "#262C36", "inline_text": "#E6EDF3",
        "pill": "#21262D", "pill_text": "#9DA7B3", "font": "sans", "code_font": "mono",
        "size": 10.5, "line_height": 1.5, "code_size": 9.6, "code_line_height": 1.55, "palette": GITHUB_DARK,
        "justify": True, "rounded": True,
    },
    "emc": {  # Effective Modern C++: Minion text, Myriad headings, Ubuntu Mono code, indigo and brown
        "page": None, "text": "#231F20", "muted": "#999999", "heading": "#231F20",
        "box": None, "box_line": None, "inline_bg": None, "inline_text": "#231F20",
        "pill": "#EEEEEE", "pill_text": "#666666", "font": "serif", "code_font": "emono",
        "size": 10.5, "line_height": 1.2, "code_size": 10, "code_line_height": 1.2,
        "palette": "emc", "justify": True, "rounded": False,
    },
}


def code_html(text, theme_name, numbered):
    """Code as coloured spans, VS Code style: line numbers, colour by role, coloured bracket pairs."""
    theme = THEMES[theme_name]
    palette = theme["palette"]
    text = text.rstrip("\n")
    lines = text.split("\n")
    width = len(str(len(lines)))
    out = []
    depth = 0
    line_number = 1

    def gutter(n):
        if not numbered:
            return ""
        return f'<span class="ln" style="color: {palette["lines"]}">{str(n).rjust(width)}    </span>'

    out.append(gutter(line_number))
    for value, role in colourise(text):
        pieces = value.split("\n")
        for i, piece in enumerate(pieces):
            if i > 0:
                line_number += 1
                if line_number > len(lines):
                    break
                out.append("\n" + gutter(line_number))
            if not piece:
                continue
            if palette == "emc":
                colour = "#9A6633" if role == "comment" else "#373694"
                out.append(f'<span style="color: {colour}">{html.escape(piece)}</span>')
                continue
            if role == "text" and piece.strip() and all(c in "()[]{}" for c in piece.strip()):
                for c in piece:
                    if c in ")]}":
                        depth = max(0, depth - 1)
                    if c in "()[]{}":
                        colour = palette["brackets"][depth % 3]
                        out.append(f'<span style="color: {colour}">{html.escape(c)}</span>')
                    else:
                        out.append(html.escape(c))
                    if c in "([{":
                        depth += 1
                continue
            colour = palette.get(role, palette["text"])
            out.append(f'<span style="color: {colour}">{html.escape(piece)}</span>' if piece.strip()
                       else html.escape(piece))
    return "".join(out)


def segments_html(segments, counter):
    out = []
    for text, kind in segments:
        piece = html.escape(text)
        if kind == "code":
            counter[0] += 1
            piece = f'&#8202;<code id="i{counter[0]}">{piece}</code>&#8202;'
        elif kind == "em":
            piece = f"<em>{piece}</em>"
        out.append(piece)
    return "".join(out)


def style_css(theme_name, for_pdf):
    t = THEMES[theme_name]
    body_font = {"sans": "DMSans, -apple-system, 'Avenir Next', sans-serif",
                 "serif": "Minion, 'Minion Pro', 'Iowan Old Style', Georgia, serif"}[t["font"]]
    head_font = ("Myriad, 'Myriad Pro', 'Avenir Next Condensed', sans-serif" if theme_name == "emc"
                 else body_font)
    code_font = {"mono": "Code, Menlo, 'SF Mono', monospace",
                 "emono": "UbuntuMono, 'Ubuntu Mono', Menlo, monospace"}[t["code_font"]]
    justify = "text-align: justify;" if t["justify"] else ""
    box = (f"background-color: {t['box']};" if (t["box"] and not for_pdf) else "")
    pad = "0" if (t["box"] and for_pdf) else ("12pt 14pt" if t["box"] else "0 0 0 17pt")
    box_margin = "14pt 12pt 8pt 12pt" if (t["box"] and for_pdf) else "8pt 0 3pt 0"
    inline = (f"background-color: {t['inline_bg']}; padding: 1px 4px; border-radius: 4px;"
              if (t["inline_bg"] and not for_pdf) else "")
    radius = "border-radius: 8px;" if not for_pdf else ""
    return f"""
body {{ font-family: {body_font}; font-size: {t['size']}pt; line-height: {t['line_height']}; color: {t['text']}; }}
p {{ margin: 0 0 8pt 0; {justify} }}
h1 {{ font-family: {head_font}; font-weight: bold; font-size: 24pt; line-height: 1.15; color: {t['heading']};
      margin: 4pt 0 10pt 0; }}
h2 {{ font-family: {head_font}; font-weight: bold; font-size: 17pt; line-height: 1.2; color: {t['heading']};
      margin: 16pt 0 6pt 0; }}
h3 {{ font-family: {head_font}; font-weight: bold; font-size: 13pt; line-height: 1.3; color: {t['heading']};
      margin: 14pt 0 4pt 0; }}
.chapnum {{ font-family: {head_font}; font-size: 54pt; line-height: 1; color: {t['muted']}; margin: 10pt 0 4pt 0; }}
.epigraph {{ font-style: italic; color: {t['muted']}; margin: 0 0 12pt 0; text-align: left; }}
ul.toc {{ margin: 0 0 14pt 0; padding: 0 0 0 14pt; color: {t['muted']}; }}
ul.toc li {{ margin: 0 0 2pt 0; }}
pre {{ font-family: {code_font}; font-size: {t['code_size']}pt; line-height: {t['code_line_height']};
       padding: {pad}; margin: {box_margin}; white-space: pre; {box} {radius}
       color: {t['text']}; }}
code {{ font-family: {code_font}; font-size: {t['code_size'] * 0.95:.1f}pt; color: {t['inline_text']}; {inline} }}
.open {{ margin: {'12pt' if for_pdf and t['box'] else '0'} 0 12pt 0; text-align: right; line-height: 1; }}
.open a {{ font-family: {code_font}; font-size: 7.5pt; color: {t['pill_text']}; text-decoration: none; }}
.num {{ font-family: {body_font}; font-size: 8pt; color: {t['muted']}; text-align: right; margin: 0 0 6pt 0; }}
img {{ display: block; margin: 8pt auto; }}
ul.body {{ margin: 0 0 6pt 0; padding: 0 0 0 16pt; }}
ul.body li {{ text-align: {'justify' if t['justify'] else 'left'}; }}
table.tocl {{ width: 100%; border-collapse: collapse; margin: 0; }}
table.tocl td {{ padding: 1.5pt 0; }}
table.tocl td.pg {{ text-align: right; width: 40pt; color: {t['muted']}; }}
table.tocl a {{ color: {t['text']}; text-decoration: none; }}
table.lv1 {{ margin-top: 9pt; }}
table.lv1 td {{ font-weight: bold; }}
table.lv2 td:first-child {{ padding-left: 16pt; }}
"""


def page_body(number, items, theme_name, links, images, for_pdf, ids):
    """One book page as HTML. ids collects element ids for boxes and links drawn later."""
    parts = [f'<p class="num">{html.escape(number)}</p>' if for_pdf else ""]
    counter = ids.setdefault("inline", [0])
    numbered = theme_name != "emc"
    toc = []

    def flush_toc():
        if toc:
            parts.append('<ul class="toc">' + "".join(f"<li>{html.escape(t)}</li>" for t in toc) + "</ul>")
            toc.clear()

    for kind, content in items:
        if kind != "toc":
            flush_toc()
        if kind == "code":
            ids["block"] = ids.get("block", 0) + 1
            n = ids["block"]
            vscode, clion = links.pop(0)
            parts.append(f'<pre id="b{n}">{code_html(content, theme_name, numbered)}</pre>')
            parts.append(f'<p class="open"><a id="v{n}" href="{vscode}">&#8599; VS Code</a>&#160;&#160;&#160;'
                         f'<a id="k{n}" href="{clion}">&#8599; CLion</a></p>')
            ids.setdefault("links", {})[f"v{n}"] = vscode
            ids["links"][f"k{n}"] = clion
        elif kind == "tocline":
            title, target, level = content
            ids["toc"] = ids.get("toc", 0) + 1
            n = ids["toc"]
            ids.setdefault("toclinks", {})[f"t{n}"] = target
            href = f' href="#p{html.escape(target)}"' if not for_pdf else ""
            parts.append(f'<table class="tocl lv{level}"><tr><td><a id="t{n}"{href}>{html.escape(title)}</a></td>'
                         f'<td class="pg">{html.escape(target)}</td></tr></table>')
        elif kind == "fig":
            name, width = images[content]
            parts.append(f'<img src="{name}" width="{width}"/>')
        elif kind == "chapnum":
            parts.append(f'<p class="chapnum">{html.escape(content)}</p>')
        elif kind == "toc":
            toc.extend(content)
        elif kind == "epigraph":
            parts.append(f'<p class="epigraph">{segments_html(content, counter)}</p>')
        elif kind in ("h1", "h2", "h3"):
            ids["head"] = ids.get("head", 0) + 1
            title = "".join(t for t, _ in content).strip()
            ids.setdefault("heads", {})[f"h{ids['head']}"] = (int(kind[1]), title)
            parts.append(f'<{kind} id="h{ids["head"]}">{segments_html(content, counter)}</{kind}>')
        elif kind == "li":
            parts.append(f'<ul class="body"><li>{segments_html(content, counter)}</li></ul>')
        else:
            parts.append(f"<p>{segments_html(content, counter)}</p>")
    flush_toc()
    return "\n".join(parts)


# ---------------------------------------------------------------- reading order

def page_figures(page):
    """Diagrams and pictures on the page, as rectangles (merged when they touch)."""
    rects = [fitz.Rect(d["rect"].x0 - 0.5, d["rect"].y0 - 0.5, d["rect"].x1 + 0.5, d["rect"].y1 + 0.5)  # lines have no height
             for d in page.get_drawings() if max(d["rect"].width, d["rect"].height) > 8]
    for image in page.get_images(full=True):
        rects += page.get_image_rects(image[0])
    merged = []
    for rect in sorted(rects, key=lambda r: r.y0):
        grown = fitz.Rect(rect.x0 - 30, rect.y0 - 14, rect.x1 + 30, rect.y1 + 14)
        for k, m in enumerate(merged):
            if m.intersects(grown):
                merged[k] = fitz.Rect(m) | rect
                break
        else:
            merged.append(fitz.Rect(rect))
    changed = True
    while changed:  # keep merging until no two pieces of a diagram are left apart
        changed = False
        for a in range(len(merged)):
            for b in range(a + 1, len(merged)):
                ra, rb = merged[a], merged[b]
                if fitz.Rect(ra.x0 - 30, ra.y0 - 14, ra.x1 + 30, ra.y1 + 14).intersects(rb):
                    merged[a] = fitz.Rect(ra) | rb
                    del merged[b]
                    changed = True
                    break
            if changed:
                break
    return [r for r in merged if (r.height > 30 and r.width > 60) or (r.height > 14 and r.width > 150)]


def prose_segments(row):
    """A line of prose as (text, kind) pieces: kind is text, code or em. Spaces come from the gaps."""
    segments, previous = [], None
    for c in row["visible"]:
        kind = "code" if c["code"] else ("em" if c["italic"] else "text")
        if previous is not None and c["x0"] - previous["x1"] > c["size"] * 0.2:
            space_kind = "code" if (kind == "code" and segments[-1][1] == "code") else (
                kind if kind == segments[-1][1] else "text")
            segments.append([" ", space_kind])
        if segments and segments[-1][1] == kind:
            segments[-1][0] += c["c"]
        else:
            segments.append([c["c"], kind])
        previous = c
    merged = []
    for text, kind in segments:
        if merged and merged[-1][1] == kind:
            merged[-1][0] += text
        else:
            merged.append([text, kind])
    return [(t, k) for t, k in merged]


def page_items(page, rows, blocks, figures, body_size):
    """Chapter openers, headings, paragraphs, code blocks and figures in reading order."""
    height = page.rect.height
    items = []
    block_at = {b["first_base"]: b for b in blocks}
    figure_at = sorted((f.y0, i) for i, f in enumerate(figures))
    paragraph, last_base = [], None
    after_title = False

    bullet = [False]
    bullet_x = [0.0]

    def flush():
        if paragraph:
            joined = []
            for line in paragraph:
                if joined and joined[-1][0].endswith("-") and line and line[0][0][:1].islower():
                    joined[-1] = (joined[-1][0][:-1], joined[-1][1])  # word split across lines
                elif joined:
                    joined.append((" ", "text"))
                joined.extend(line)
            items.append(("li" if bullet[0] else "p", joined))
            paragraph.clear()
            bullet[0] = False

    leaders = re.compile(r"(?:\.\s?){4,}")  # dot leaders, packed (....) or spaced (. . . .)
    toc_page = sum(1 for r in rows if leaders.search("".join(c["c"] for c in r["chars"]))) >= 3
    for row in rows:
        if toc_page and not row["is_code"] and row["size"] < body_size * 1.15:
            if row["base"] < height * 0.07 or row["base"] > height * 0.95:
                continue
            text = "".join(t for t, _ in prose_segments(row)).strip()
            m = re.match(r"^(.*?)[\s.…]*?\s*([0-9]+|[ivxlcdm]+)$", text)
            if m and m.group(1).strip(" ."):
                title = re.sub(r"(?:[\s.]){4,}$", "", m.group(1)).strip(" .")
                items.append(("tocline", (title, m.group(2), 1 if row["bold"] else 2)))
            continue
        while figure_at and figure_at[0][0] <= row["base"]:
            flush()
            items.append(("fig", figure_at.pop(0)[1]))
        if any(f.y0 - 2 <= row["base"] <= f.y1 + 2 for f in figures):
            continue  # labels inside a diagram are part of its picture
        if row["base"] in block_at:
            flush()
            items.append(("code", format_code(block_as_text(block_at[row["base"]]))))
            last_base = None
            continue
        if row["is_code"]:
            continue
        if row["size"] < body_size * 2 and (row["base"] < height * 0.07 or row["base"] > height * 0.95):
            continue  # running heads and page numbers
        segments = prose_segments(row)
        text = "".join(t for t, _ in segments).strip()
        if not text:
            continue
        if row["size"] >= body_size * 2.5 and len(text) <= 3:
            flush()
            items.append(("chapnum", text))
            continue
        opener = any(k == "chapnum" for k, _ in items)
        if not opener and text.startswith("•"):  # a bullet in running text starts a list item
            flush()
            bullet[0] = True
            after = [c for c in row["visible"] if c["c"] != "\u2022"]
            bullet_x[0] = after[0]["x0"] if after else row["x0"]
            segments = [(t.lstrip("• ") if i == 0 else t, k) for i, (t, k) in enumerate(segments)]
            paragraph.append(segments)
            last_base = row["base"]
            continue
        if items and items[-1][0] == "toc" and "•" not in text and row["size"] < body_size * 1.15:
            items[-1][1][-1] += ": " + text  # sub-sections of the entry above
            continue
        if "•" in text:  # the list of sections on a chapter's opening page
            flush()
            entries = [e.strip(" ;") for e in text.split("•") if e.strip(" ;")]
            if items and items[-1][0] == "toc":
                items[-1] = ("toc", items[-1][1] + entries)
            else:
                items.append(("toc", entries))
            continue
        if row["size"] >= body_size * 1.15 and row["bold"]:
            flush()
            level = "h1" if row["size"] >= body_size * 1.8 else ("h2" if row["size"] >= body_size * 1.4 else "h3")
            items.append((level, segments))
            after_title = level == "h1"
            last_base = None
            continue
        if after_title and all(k == "em" or not t.strip() for t, k in segments):
            if items and items[-1][0] == "epigraph" and not text.startswith(("–", "—", "-")):
                items[-1] = ("epigraph", items[-1][1] + [(" ", "text")] + segments)
            else:
                items.append(("epigraph", segments))
            continue
        after_title = False
        if last_base is not None and row["base"] - last_base > row["size"] * 1.9:
            flush()
        elif bullet[0] and row["x0"] < bullet_x[0] - 3:
            flush()  # back at the margin: the list item is over
        paragraph.append(segments)
        last_base = row["base"]
    flush()
    for _, index in figure_at:
        items.append(("fig", index))
    return items


# ---------------------------------------------------------------- writing

def code_links(path):
    vscode = "vscode://file" + urllib.parse.quote(path)
    clion = ("jetbrains://clion/navigate/reference?project=code&path="
             + urllib.parse.quote(os.path.basename(path)))
    return vscode, clion


def render_pdf(book, pages, theme_name, fonts, figure_images, path):
    """Typeset each book page as one PDF page, then draw rounded code boxes and code pills behind the text."""
    t = THEMES[theme_name]
    archive = fitz.Archive()
    for role, data in fonts.items():
        archive.add(data, role + ".font")
    for name, (data, _w) in figure_images.items():
        archive.add(data, name)
    css = font_face_css(fonts, inline=False) + "\n" + style_css(theme_name, True)
    buffer = io.BytesIO()
    writer = fitz.DocumentWriter(buffer)
    decorations = []
    for index, number, items, links, local_paths in pages:
        source = book[index].rect
        width, margin = source.width + 80, 48
        ids = {}
        body = page_body(number, items, theme_name, list(links), {k: (k, v[1]) for k, v in figure_images.items()},
                         True, ids)
        # measure, then lay out on a page exactly that tall
        story = fitz.Story(html=body, user_css=css, archive=archive)
        _more, filled = story.place(fitz.Rect(margin, margin, width - margin, 20000))
        height = max(source.height, fitz.Rect(filled).y1 + margin)
        story = fitz.Story(html=body, user_css=css, archive=archive)
        device = writer.begin_page(fitz.Rect(0, 0, width, height))
        story.place(fitz.Rect(margin, margin, width - margin, height))
        found = []
        story.element_positions(lambda p: found.append((p.id, fitz.Rect(p.rect))) if p.id else None)
        story.draw(device)
        writer.end_page()
        decorations.append((found, ids, local_paths))
    writer.close()

    doc = fitz.open("pdf", buffer.getvalue())
    label_index = {}
    for i, (_index, number, *_rest) in enumerate(pages):
        label_index.setdefault(number.lower(), i)
    outline = []
    for page_no, (page, (found, ids, local_paths)) in enumerate(zip(doc, decorations)):
        links = ids.get("links", {})
        for element_id, (level, title) in ids.get("heads", {}).items():
            numbered = re.match(r"^(\d+(?:\.\d+)*)\s", title)
            if numbered:  # 3.2.1 is a third-level entry, whatever its type size
                level = numbered.group(1).count(".") + 1
            if title:
                outline.append([level, title, page_no + 1])
        seen = set()
        for element_id, rect in found:
            if rect.width < 1 or (element_id, tuple(rect)) in seen:
                continue
            seen.add((element_id, tuple(rect)))
            if element_id.startswith("b") and t["box"]:
                rect = fitz.Rect(rect.x0 - 12, rect.y0 - 9, rect.x1 + 12, rect.y1 + 7)
                page.draw_rect(rect, color=hex_to_rgb(t["box_line"]), fill=hex_to_rgb(t["box"]), width=0.6,
                               radius=min(0.06, 10 / max(rect.height, 1)), overlay=False)
            elif element_id.startswith("i") and t["inline_bg"]:
                pill = fitz.Rect(rect.x0 - 3.5, rect.y0 + 1, rect.x1 + 3.5, rect.y1)
                page.draw_rect(pill, color=None, fill=hex_to_rgb(t["inline_bg"]),
                               radius=min(0.3, 4 / max(pill.height, 1)), overlay=False)
            elif element_id.startswith("t") and element_id[1:].isdigit():
                target = ids.get("toclinks", {}).get(element_id, "").lower()
                if target in label_index:  # contents entries jump to their page
                    row = fitz.Rect(rect.x0, rect.y0, page.rect.width - 48, rect.y1)
                    page.insert_link({"kind": fitz.LINK_GOTO, "from": row, "page": label_index[target],
                                      "to": fitz.Point(0, 0)})
            elif element_id[0] in "vk" and element_id[1:].isdigit():
                pill = fitz.Rect(rect.x0 - 5, rect.y0 - 1, rect.x1 + 5, rect.y1 + 2)
                page.draw_rect(pill, color=None, fill=hex_to_rgb(t["pill"]), radius=0.45, overlay=False)
                # Preview won't open app links (vscode://), so the PDF opens the example file itself
                target = local_paths[int(element_id[1:]) - 1]
                page.insert_link({"kind": fitz.LINK_URI, "from": pill,
                                  "uri": ("file://" + urllib.parse.quote(target)) if element_id[0] == "v"
                                  else links[element_id]})
        if t["page"]:  # drawn last so it ends up beneath everything else
            page.draw_rect(page.rect, color=None, fill=hex_to_rgb(t["page"]), overlay=False)
    if outline:  # the sidebar in Preview: every chapter and section, clickable
        top = min(level for level, _t, _p in outline)
        fixed, last = [], top - 1
        for level, title, page_no in outline:
            level = min(level - top + 1, last + 1)
            fixed.append([level, title, page_no]); last = level
        doc.set_toc(fixed)
    doc.save(path, garbage=3, deflate=True)


def write_html(pages, path, title, theme_name, fonts, figure_images):
    t = THEMES[theme_name]
    css = font_face_css(fonts, inline=True) + "\n" + style_css(theme_name, False)
    images = {k: ("data:image/png;base64," + base64.b64encode(v[0]).decode(), v[1])
              for k, v in figure_images.items()}
    parts = []
    ids = {}
    for index, number, items, links, _paths in pages:
        parts.append(f'<div class="page" id="p{html.escape(number)}">Page {html.escape(number)}</div>')
        parts.append(page_body(number, items, theme_name, list(links), images, False, ids))
    page_bg = t["page"] or "#FFFFFF"
    box_line = f"border: 1px solid {t['box_line']};" if t["box_line"] else ""
    page_html = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<style>
{css}
html {{ background: {page_bg}; }}
body {{ max-width: 44rem; margin: 0 auto; padding: 1rem 1.2rem; font-size: 18px; background: {page_bg}; }}
pre {{ overflow-x: auto; font-size: 14px; {box_line} }}
.open a {{ background: {t['pill']}; padding: 3px 8px; border-radius: 10px; font-size: 11px; }}
.page {{ position: sticky; top: 3rem; background: {page_bg}; color: {t['muted']}; font: 600 .8rem -apple-system, sans-serif;
         border-top: 1px solid {t['box_line'] or '#ddd'}; margin-top: 1.5rem; padding: .3rem 0; scroll-margin-top: 3.2rem; }}
.bar {{ position: sticky; top: 0; z-index: 2; background: {page_bg}; display: flex; gap: .5rem; align-items: center;
        padding: .5rem 0; border-bottom: 1px solid {t['box_line'] or '#ddd'}; font-family: -apple-system, sans-serif; }}
.bar input {{ width: 5rem; font-size: 1rem; padding: .3rem; }} .bar button {{ font-size: .95rem; padding: .35rem .7rem; }}
.ln {{ user-select: none; -webkit-user-select: none; }}
pre[contenteditable] {{ outline: none; caret-color: {t['text']}; }}
pre[contenteditable]:focus {{ box-shadow: 0 0 0 2px {t['box_line'] or '#999'}; }}
.open button {{ font: 11px Code, Menlo, monospace; background: {t['pill']}; color: {t['pill_text']}; border: 0;
               padding: 3px 8px; border-radius: 10px; margin-left: 6px; cursor: pointer; }}
body.code-only p:not(.open), body.code-only h1, body.code-only h2, body.code-only h3, body.code-only img,
body.code-only ul {{ display: none; }}
img {{ max-width: 100%; }}
</style></head><body>
<div class="bar">
  <form onsubmit="var e=document.getElementById('p'+this.n.value); if(e) e.scrollIntoView(); return false;">
    <input name="n" placeholder="Page" inputmode="numeric"> <button>Go</button>
  </form>
  <button onclick="document.body.classList.toggle('code-only'); this.textContent =
    document.body.classList.contains('code-only') ? 'Show text' : 'Code only';">Code only</button>
</div>
{chr(10).join(parts)}
<script>
// Every code example can be edited in place; edits are kept in this browser. Copy and Save leave the line numbers out.
const code = pre => {{ const c = pre.cloneNode(true); c.querySelectorAll('.ln').forEach(n => n.remove()); return c.textContent; }};
const store = (() => {{ try {{ localStorage.setItem('_p', '1'); return localStorage; }} catch (e) {{ return null; }} }})();
document.querySelectorAll('pre[id]').forEach(pre => {{
  pre.contentEditable = 'true'; pre.spellcheck = false;
  const key = 'parser:' + document.title + ':' + pre.id;
  if (store && store.getItem(key)) pre.innerHTML = store.getItem(key);
  pre.querySelectorAll('.ln').forEach(n => n.contentEditable = 'false');
  pre.addEventListener('input', () => {{ if (store) store.setItem(key, pre.innerHTML); }});
  const bar = pre.nextElementSibling;
  if (!bar) return;
  const copy = document.createElement('button'); copy.textContent = 'Copy';
  copy.onclick = () => navigator.clipboard.writeText(code(pre)).then(() => {{ copy.textContent = 'Copied'; setTimeout(() => copy.textContent = 'Copy', 1200); }});
  const save = document.createElement('button'); save.textContent = 'Save .cpp';
  save.onclick = () => {{ const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([code(pre)], {{ type: 'text/plain' }}));
    a.download = pre.id + '.cpp'; a.click(); }};
  const reset = document.createElement('button'); reset.textContent = 'Reset';
  reset.onclick = () => {{ if (store) store.removeItem(key); location.reload(); }};
  bar.append(copy, save, reset);
}});
</script>
</body></html>"""
    with open(path, "w", encoding="utf-8") as f:
        f.write(page_html)


def write_markdown(pages, path):
    out = []
    for _index, number, items, _links, _paths in pages:
        out.append(f"---\n\n**Page {number}**\n")
        for kind, content in items:
            if kind == "code":
                out.append(f"```cpp\n{content}\n```\n")
            elif kind == "fig":
                continue
            elif kind == "chapnum":
                out.append(f"# Chapter {content}\n")
            elif kind == "toc":
                out.append("\n".join(f"- {e}" for e in content) + "\n")
            elif kind == "tocline":
                title, target, level = content
                out.append(("" if level == 1 else "  ") + f"- [{title}](#page-{target}) {target}")
            else:
                text = "".join(f"`{t}`" if k == "code" else (f"*{t.strip()}* " if k == "em" else t)
                               for t, k in content).strip()
                out.append({"h1": "# ", "h2": "## ", "h3": "### ", "li": "- "}.get(kind, "") + text + "\n")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(out))


# ---------------------------------------------------------------- main

def parse_pages(spec, count):
    if not spec:
        return range(count)
    first, _, last = spec.partition("-")
    return range(int(first) - 1, min(int(last or first), count))


def email_files(address, subject, files):
    """Send the editions with the Mac's Mail app, so one run can be read anywhere."""
    files = [f for f in files if os.path.exists(f)]
    q = lambda v: v.replace("\\", "\\\\").replace('"', '\\"')
    attach = "\n".join(f'make new attachment with properties {{file name:(POSIX file "{q(f)}")}} at after the last paragraph'
                       for f in files)
    script = f'''tell application "Mail"
  set m to make new outgoing message with properties {{subject:"{q(subject)}", content:"Your Parser editions are attached." & return & return, visible:false}}
  tell m
    make new to recipient at end of to recipients with properties {{address:"{q(address)}"}}
    tell content
      {attach}
    end tell
  end tell
  delay 2
  send m
end tell'''
    if not shutil.which("osascript"):
        print("Emailing needs a Mac with Mail set up; skipped.")
        return
    result = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
    print(f"emailed {len(files)} files to {address}" if result.returncode == 0
          else f"couldn't email: {result.stderr.strip()}")


def default_out(pdf, name):
    """iCloud Drive/Parser/<book> when iCloud is there (so it reaches the phone), else beside the PDF."""
    icloud = os.path.expanduser("~/Library/Mobile Documents/com~apple~CloudDocs")
    if os.path.isdir(icloud):
        return os.path.join(icloud, "Parser", name)
    return os.path.join(os.path.dirname(os.path.abspath(pdf)), "Parser", name)


def main():
    here = os.path.dirname(os.path.realpath(__file__))
    parser = argparse.ArgumentParser(
        prog="parser", description="Re-set an ugly programming book as a beautiful one.")
    parser.add_argument("pdf", help="the book")
    parser.add_argument("-o", "--out", help="output folder (default: iCloud Drive/Parser/<book>, with light/, dark/ and code/ inside)")
    parser.add_argument("-p", "--pages", help="only these pages, e.g. 30-40")
    parser.add_argument("-e", "--editions", default="light,dark",
                        help="comma list from light, dark, emc (default: light,dark; emc is added with --emc)")
    parser.add_argument("--emc", metavar="PDF", help="your Effective Modern C++ PDF, for the EMC-style edition's fonts")
    parser.add_argument("--no-html", action="store_true", help="PDFs only")
    parser.add_argument("--open", action="store_true", help="open the output folder when done")
    parser.add_argument("--email", metavar="ADDRESS", help="email the finished PDFs and HTML pages to this address (Mac Mail)")
    parser.add_argument("--detect", choices=["either", "colour", "font"], default="either",
                        help="how code is recognised in the book (default: blue text or a typewriter font)")
    args = parser.parse_args()

    book = fitz.open(args.pdf)
    fonts = load_fonts(args.emc, os.path.join(here, "fonts"))
    name = os.path.splitext(os.path.basename(args.pdf))[0]
    out_dir = os.path.abspath(os.path.expanduser(args.out or default_out(args.pdf, name)))
    code_dir = os.path.join(out_dir, "code")
    os.makedirs(code_dir, exist_ok=True)
    wanted = [e.strip() for e in args.editions.split(",") if e.strip()]
    if args.emc and "emc" not in wanted:
        wanted.append("emc")
    if "emc" in wanted and "serif" not in fonts:
        print("The emc edition needs --emc with your Effective Modern C++ PDF; skipping it.")
        wanted.remove("emc")

    indices = list(parse_pages(args.pages, len(book)))
    analysed, sizes = {}, []
    for index in indices:
        rows = page_rows(book[index], args.detect)
        analysed[index] = (rows, code_blocks(rows), page_figures(book[index]))
        sizes += [r["size"] for r in rows if not r["is_code"]]
    body_size = statistics.median(sizes) if sizes else 10

    pages, figure_images, examples = [], {}, 0
    for index in indices:
        rows, blocks, figures = analysed[index]
        number = book[index].get_label() or str(index + 1)
        items = page_items(book[index], rows, blocks, figures, body_size)
        links, paths, counter, final = [], [], 0, []
        for kind, content in items:
            if kind == "code":
                counter += 1
                examples += 1
                file = os.path.join(code_dir, f"p{number.zfill(3)}-{counter}.cpp")
                with open(file, "w", encoding="utf-8") as f:
                    f.write(f"// {name}, page {number}, example {counter}\n\n{content}\n")
                links.append(code_links(file))
                paths.append(file)
                final.append((kind, content))
            elif kind == "fig":
                key = f"fig-{index}-{content}.png"
                rect = figures[content]
                figure_images[key] = (book[index].get_pixmap(dpi=220, clip=rect).tobytes("png"), round(rect.width))
                final.append((kind, key))
            else:
                final.append((kind, content))
        pages.append((index, number, final, links, paths))
        print(f"\rread page {number} ({len(pages)}/{len(indices)})", end="", flush=True)
    print()

    for theme_name in wanted:  # Parser/<book>/light/<book>.pdf, .html, .md (and dark/, emc/)
        folder = os.path.join(out_dir, theme_name)
        os.makedirs(folder, exist_ok=True)
        render_pdf(book, pages, theme_name, fonts, figure_images, os.path.join(folder, f"{name}.pdf"))
        if not args.no_html:
            write_html(pages, os.path.join(folder, f"{name}.html"), name, theme_name, fonts, figure_images)
        write_markdown(pages, os.path.join(folder, f"{name}.md"))
        print(f"wrote {theme_name}/", flush=True)
    print(f"{examples} code examples in {code_dir}")
    print(f"done: {out_dir}")
    if args.email:
        files = [os.path.join(out_dir, e, f"{name}.{ext}") for e in wanted for ext in ("pdf", "html")]
        email_files(args.email, f"{name}, set by Parser", files)
    if args.open and shutil.which("open"):
        subprocess.run(["open", out_dir])


if __name__ == "__main__":
    main()
