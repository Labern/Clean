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
import atexit
import hashlib
import tempfile
import sys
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
# Amber types, green strings, red variables, teal operators, grey comments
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
            nxt = "<<"  # The lexer splits << into two < signs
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
    font = span["font"].lower()
    mono = any(hint in font for hint in MONO_HINTS)
    # Blue type is code, unless it is set in the book's serif text face: that is a link, a cross-reference
    # or a chapter's coloured introduction (Programming: Principles and Practice sets all three in blue Times)
    serif = any(hint in font for hint in ("times", "georgia", "garamond", "minion", "palatino", "caslon",
                                          "baskerville", "roman", "serif")) and "sans" not in font
    blue = b >= 100 and b > r + 50 and b > g + 30 and not serif
    if mode == "colour":
        return blue
    if mode == "font":
        return mono
    return blue or mono


LIGATURES = {"\ufb00": "ff", "\ufb01": "fi", "\ufb02": "fl", "\ufb03": "ffi", "\ufb04": "ffl", "\ufb05": "st",
             "\ufb06": "st"}


EBOOK_JUNK = ("clickheretoviewcodeimage", "clickheretoviewimage")

CODE_ASCII = {"\u2212": "-", "\u2013": "-", "\u2217": "*", "\u02dc": "~", "\u223c": "~", "\u02c6": "^",
              "\u2018": "'", "\u2019": "'", "\u201c": '"', "\u201d": '"', "\u2032": "'", "\u2033": '"',
              "\u00a0": " ", "\u2009": " "}


def page_rows(page, mode):
    """Every line on the page, top to bottom, as a list of characters."""
    chars = []
    for block in page.get_text("rawdict")["blocks"]:
        for line in block.get("lines", []):
            for span in line["spans"]:
                code = is_code_span(span, mode) and span["size"] < 20  # Huge chapter numbers are not code
                bold = "bold" in span["font"].lower() or bool(span["flags"] & 16)
                italic = ("italic" in span["font"].lower() or "oblique" in span["font"].lower()
                          or bool(span["flags"] & 2))
                for ch in span["chars"]:
                    x0, y0, x1, y1 = ch["bbox"]
                    c = LIGATURES.get(ch["c"], ch["c"])
                    if code:  # Books print code with typographic look-alikes; a compiler needs the real characters
                        c = CODE_ASCII.get(c, c)
                    chars.append({"c": c, "x0": x0, "y0": y0, "x1": x1, "y1": y1,
                                  "base": ch["origin"][1], "code": code,
                                  "size": span["size"], "bold": bold, "italic": italic})
    rows = collections.defaultdict(list)
    for ch in chars:
        rows[round(ch["base"])].append(ch)
    result = []
    for key in sorted(rows):
        row = sorted(rows[key], key=lambda c: c["x0"])
        visible = []
        for k, c in enumerate(row):  # A space the PDF really has counts, however tight it is set
            if c["c"].strip():
                c["space_before"] = k > 0 and not row[k - 1]["c"].strip()
                visible.append(c)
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
    # One block runs until prose interrupts it: blank lines inside a function stay inside its box.
    groups, prose_between = [], True
    for row in rows:
        if not row["is_code"]:
            prose_between = True
            continue
        if prose_between or row["base"] - groups[-1][-1]["base"] > line_height * 4.5:
            groups.append([row])
        else:
            groups[-1].append(row)
        prose_between = False

    blocks = []
    for group in groups:
        size = statistics.median(r["size"] for r in group)
        runs = []
        for row in group:
            run, previous_x1 = None, None
            for c in row["visible"]:
                gap = None if previous_x1 is None else c["x0"] - previous_x1
                if gap is None or gap > size * 1.2:
                    run = {"x": c["x0"], "base": c["base"], "text": "", "x1": c["x1"]}
                    runs.append(run)
                elif gap > size * 0.15:
                    run["text"] += " " * max(1, round(gap / (size * 0.28)))  # Spaces as printed
                run["text"] += c["c"]
                run["x1"] = c["x1"]
                previous_x1 = c["x1"]
        chars = [c for r in group for c in r["visible"]]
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
            lines[key - 0.5] = ""  # Keep the blank line between parts of a block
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

CLANG_STYLE = ("{BasedOnStyle: LLVM, IndentWidth: 4, ColumnLimit: 0, BreakBeforeBraces: Allman, "
               "AllowShortFunctionsOnASingleLine: All, AllowShortBlocksOnASingleLine: Always, "
               "AlignTrailingComments: true, SpacesBeforeTrailingComments: 2, ReflowComments: false, "
               "PointerAlignment: Left, AccessModifierOffset: -4, "
               "AlwaysBreakTemplateDeclarations: Yes, SortIncludes: Never, KeepEmptyLinesAtTheStartOfBlocks: true}")


WRAP = 66  # Characters that fit in a code panel beside the line numbers


def split_comment(line):
    """(code, comment) for a line with a trailing // comment outside any string; comment is None otherwise."""
    quote = None
    for i, ch in enumerate(line):
        if quote:
            if ch == "\\":
                continue
            if ch == quote and line[i - 1] != "\\":
                quote = None
        elif ch in "\"'":
            quote = ch
        elif line.startswith("//", i):
            return line[:i].rstrip(), line[i + 2:].strip()
    return line, None


def wrap_words(words, indent, limit):
    lines, current = [], ""
    for w in words:
        if current and len(indent) + len(current) + 1 + len(w) > limit:
            lines.append(current)
            current = w
        else:
            current = (current + " " + w).strip()
    if current:
        lines.append(current)
    return lines


def wrap_code(text, limit=None):
    """Lines too long for the panel. A trailing comment moves onto its own line above the code (wrapped if
    it is long itself); long code breaks after a comma or space with a deeper indent. Every step makes the
    line shorter, so this always ends; a line that can't be broken is left whole."""
    limit = limit or WRAP
    text = text.strip("\n")
    out = []
    for line in text.split("\n"):
        if len(line) <= limit:
            out.append(line)
            continue
        indent = line[:len(line) - len(line.lstrip())]
        code, comment = split_comment(line)
        if comment is not None and code.strip():
            line = code + "  // " + comment  # First give back the alignment padding before the comment
            if len(line) <= limit:
                out.append(line)
                continue
        column = line.index("//", len(code)) if comment is not None else 0
        if comment is not None and code.strip() and column <= limit - 22:
            # Short code, long comment: the comment stays beside its code and wraps in its own column
            parts = wrap_words(comment.split(), " " * column + "// ", limit)
            out.append(line[:column] + "// " + parts[0])
            out += [" " * column + "// " + part for part in parts[1:]]
            continue
        if comment is not None and code.strip():
            out += [indent + "// " + part for part in wrap_words(comment.split(), indent + "// ", limit)]
            line = code
        elif comment is not None:  # A comment line on its own
            out += [indent + "// " + part for part in wrap_words(comment.split(), indent + "// ", limit)]
            continue
        first = True
        while len(line) > limit:
            body_start = len(line) - len(line.lstrip())
            outside, quote = [], None  # Break points outside string and character literals only
            for i, ch in enumerate(line):
                if quote:
                    if ch == quote and line[i - 1] != "\\":
                        quote = None
                elif ch in "\"'":
                    quote = ch
                elif ch == " " and body_start < i < limit:
                    outside.append((line[i - 1] == ",", i))
            commas = [i for c, i in outside if c]
            cut = max(commas) if commas else (max(i for _c, i in outside) if outside else -1)
            if cut <= body_start + 4:
                break  # Nothing sensible to break at
            out.append(line[:cut].rstrip())
            line = indent + " " * 8 + line[cut:].strip()
            if first is False and len(line) >= len(out[-1]):
                break
            first = False
        out.append(line)
    return "\n".join(out)


C_FAMILY = re.compile(r"[;{}]\s*$|#include|::|->|\bstd::|\btemplate\s*<|\b(int|void|char|double|auto|const|class|struct|public|private)\b", re.M)
NOT_C = re.compile(r"^\s*(def |elif |import \w+$|from \w+ import|fn |let mut |func |end$|puts |print\()|:\s*$", re.M)


def is_c_family(text):
    """C, C++, Java, C#, JavaScript: clang-format knows these. Python, Ruby, Go, Rust and the rest keep their spacing."""
    return bool(C_FAMILY.search(text)) and len(NOT_C.findall(text)) <= len(C_FAMILY.findall(text)) // 3


def format_code(text):
    """Proper spacing with clang-format (int x = 10, i != n, a << b) for C-family code; anything else as printed."""
    if not is_c_family(text) or not re.search(r"[;{}#]", text):
        return text  # Not code clang-format understands (a list of bare literals, Python...): keep it as printed
    try:
        result = subprocess.run(["clang-format", "--style=" + CLANG_STYLE, "--assume-filename=x.cpp"],
                                input=text, capture_output=True, text=True, timeout=20)
        if result.returncode == 0 and result.stdout.strip():
            # A fragment cut off at a page break can leave "}" and ";" on separate lines
            out = re.sub(r"\}\n\s*;", "};", result.stdout.rstrip("\n"))
            # The formatter only fixes spacing and brace placement. If any character changed or moved, it
            # misread the code: keep it as printed.
            squash = lambda t: re.sub(r"\s+", "", t)
            if squash(out) == squash(text):
                return out
    except (OSError, subprocess.SubprocessError):
        pass
    return text


# ---------------------------------------------------------------- fonts

EMC_FONTS = {  # Role -> font name inside Effective Modern C++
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
                continue  # Browsers can't use the fonts lifted from the PDF; they fall back to system fonts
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
        "box": "#F6F8FA", "box_line": "#D8DEE4", "inline_bg": "#E9F0FA", "inline_line": "#C8D7EC", "inline_text": "#0550AE",
        "pill": "#EAEEF2", "pill_text": "#57606A", "font": "sans", "code_font": "mono",
        "size": 10.5, "line_height": 1.5, "code_size": 9.6, "code_line_height": 1.55, "palette": GITHUB_LIGHT,
        "justify": True, "rounded": True,
    },
    "dark": {
        "page": "#0D1117", "text": "#D7DDE4", "muted": "#7D8590", "heading": "#F0F6FC",
        "box": "#161B22", "box_line": "#30363D", "inline_bg": "#1C2736", "inline_line": "#2F4562", "inline_text": "#A5D6FF",
        "pill": "#21262D", "pill_text": "#9DA7B3", "font": "sans", "code_font": "mono",
        "size": 10.5, "line_height": 1.5, "code_size": 9.6, "code_line_height": 1.55, "palette": GITHUB_DARK,
        "justify": True, "rounded": True,
    },
    "emc": {  # Effective Modern C++: Minion text, Myriad headings, Ubuntu Mono code, indigo and brown
        "page": None, "text": "#231F20", "muted": "#999999", "heading": "#231F20",
        "box": None, "box_line": None, "inline_bg": None, "inline_line": None, "inline_text": "#231F20",
        "pill": "#EEEEEE", "pill_text": "#666666", "font": "serif", "code_font": "emono",
        "size": 10.5, "line_height": 1.2, "code_size": 10, "code_line_height": 1.2,
        "palette": "emc", "justify": True, "rounded": False,
    },
}


def code_html(text, theme_name, numbered, classes=False):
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
        if classes:
            return f'<span class="ln">{str(n).rjust(width)}    </span>'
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
                    if c in "()[]{}" and classes:
                        out.append(f'<span class="br{depth % 3}">{html.escape(c)}</span>')
                    elif c in "()[]{}":
                        colour = palette["brackets"][depth % 3]
                        out.append(f'<span style="color: {colour}">{html.escape(c)}</span>')
                    else:
                        out.append(html.escape(c))
                    if c in "([{":
                        depth += 1
                continue
            if classes:
                out.append(f'<span class="r-{role}">{html.escape(piece)}</span>' if piece.strip() else html.escape(piece))
                continue
            colour = palette.get(role, palette["text"])
            out.append(f'<span style="color: {colour}">{html.escape(piece)}</span>' if piece.strip()
                       else html.escape(piece))
    return "".join(out)


def segments_html(segments, counter, pills=True):
    out = []
    for index, (text, kind) in enumerate(segments):
        piece = html.escape(text)
        after = segments[index + 1][0][:1] if index + 1 < len(segments) else ""
        if kind == "code" and not pills:
            piece = f'<span class="tc">{piece}</span>'
        elif kind == "code":
            counter[0] += 1
            tail = "&#8202;" if after and after in ".,;:!?)]’'\"" else "&#8201;"  # A hair's room before punctuation
            piece = f'&#8201;<code id="i{counter[0]}">{piece}</code>{tail}'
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
    box_margin = "20pt 12pt 8pt 12pt" if (t["box"] and for_pdf) else "16pt 0 3pt 0"
    inline = (f"background-color: {t['inline_bg']}; border: 1px solid {t['inline_line']}; padding: .1em .4em; border-radius: 5px;"
              if (t["inline_bg"] and not for_pdf) else "")
    radius = "border-radius: 8px;" if not for_pdf else ""
    return f"""
body {{ font-family: {body_font}; font-size: {t['size']}pt; line-height: {t['line_height']}; color: {t['text']}; }}
p {{ margin: 0 0 8pt 0; {justify} }}
h1 {{ font-family: {head_font}; font-weight: bold; font-size: {t['size'] * 2.4:.1f}pt; line-height: 1.15; color: {t['heading']};
      margin: 4pt 0 10pt 0; }}
h2 {{ font-family: {head_font}; font-weight: bold; font-size: {t['size'] * 1.75:.1f}pt; line-height: 1.2; color: {t['heading']};
      margin: 26pt 0 8pt 0; }}
h3 {{ font-family: {head_font}; font-weight: bold; font-size: {t['size'] * 1.4:.1f}pt; line-height: 1.3; color: {t['heading']};
      margin: 22pt 0 6pt 0; }}
.chapnum {{ font-family: {head_font}; font-size: 54pt; line-height: 1; color: {t['muted']}; margin: 10pt 0 4pt 0; }}
.epigraph {{ font-style: italic; color: {t['muted']}; margin: 0 0 4pt 0; text-align: left; }}
.attrib {{ color: {t['muted']}; margin: 0 0 14pt 0; text-align: left; }}
ul.toc {{ margin: 0 0 14pt 0; padding: 0 0 0 14pt; color: {t['muted']}; }}
ul.toc li {{ margin: 0 0 2pt 0; }}
pre {{ font-family: {code_font}; font-size: {t['code_size']}pt; line-height: {t['code_line_height']};
       padding: {pad}; margin: {box_margin}; white-space: pre; {box} {radius}
       color: {t['text']}; }}
code {{ font-family: {code_font}; font-size: {t['code_size']:.1f}pt; color: {t['inline_text']}; {inline} }}
.open {{ margin: {'12pt' if for_pdf and t['box'] else '0'} 0 12pt 0; text-align: right; line-height: 1; }}
.open a {{ font-family: {code_font}; font-size: 7.5pt; color: {t['pill_text']}; text-decoration: none; }}
.num {{ font-family: {body_font}; font-size: 8pt; color: {t['muted']}; text-align: right; margin: 0 0 6pt 0; }}
img {{ display: block; margin: 8pt auto; }}
ul.body {{ margin: 0 0 6pt 0; padding: 0 0 0 16pt; }}
ul.body li {{ text-align: {'justify' if t['justify'] else 'left'}; }}
table.data {{ width: 100%; border-collapse: collapse; margin: 10pt 0 12pt 0; font-size: {t['size'] * 0.9:.1f}pt;
              border-top: 0.8pt solid {t['box_line'] or '#999'}; border-bottom: 0.8pt solid {t['box_line'] or '#999'}; }}
table.data th {{ font-weight: bold; text-align: center; padding: 4pt 0 5pt 0; border-bottom: 0.8pt solid {t['box_line'] or '#999'}; color: {t['heading']}; }}
table.data td {{ padding: 2.5pt 10pt 2.5pt 0; vertical-align: top; text-align: left; }}
.tc {{ font-family: {code_font}; color: {t['inline_text']}; }}
table.nl {{ width: 100%; border-collapse: collapse; margin: 0 0 5pt 0; }}
table.nl td {{ vertical-align: top; padding: 0; }}
table.nl td.mk {{ width: 24pt; color: {t['muted']}; font-variant-numeric: tabular-nums; }}
table.nl td.tx {{ {justify} }}
table.tocl {{ width: 100%; border-collapse: collapse; margin: 0; }}
table.tocl td {{ padding: 1.5pt 0; }}
table.tocl td.pg {{ text-align: right; width: 40pt; color: {t['muted']}; }}
table.tocl a {{ color: {t['text']}; text-decoration: none; }}
table.lv0 {{ margin-top: 16pt; }}
table.lv0 td {{ font-weight: bold; font-size: {t['size'] * 1.15:.1f}pt; color: {t['heading']}; }}
table.lv1 {{ margin-top: 9pt; }}
table.lv1 td {{ font-weight: bold; }}
table.lv2 td:first-child {{ padding-left: 16pt; }}
table.lv3 td:first-child {{ padding-left: 32pt; }}
table.lv4 td:first-child {{ padding-left: 48pt; }}
"""


def page_body(number, items, theme_name, links, images, for_pdf, ids):
    """One book page as HTML. ids collects element ids for boxes and links drawn later."""
    parts = [f'<p class="num">{html.escape(number)}</p>' if for_pdf else ""]
    counter = ids.setdefault("inline", [0])
    numbered = theme_name != "emc"
    toc = []

    def flush_toc():
        if toc:
            parts.append('<ul class="toc">' + "".join(f"<li>{segments_html(t, counter)}</li>" for t in toc) + "</ul>")
            toc.clear()

    for kind, content in items:
        if kind != "toc":
            flush_toc()
        if kind == "code":
            ids["block"] = ids.get("block", 0) + 1
            n = ids["block"]
            vscode, clion = links.pop(0)
            shown = wrap_code(content) if for_pdf else content  # The page has a fixed width; a screen can scroll
            parts.append(f'<pre id="b{n}">{code_html(shown, theme_name, numbered, classes=not for_pdf and theme_name != "emc")}</pre>')
            ask = ""
            if ASK_AI["on"]:
                prompt = (f"I'm reading {ASK_AI['book']}. This is a code snippet. Explain it to me, and the context "
                          f"it's in, in the book. Keep your answer concise, and answer any questions I have.\n\n{content}")
                ask = (f'&#8195;&#8195;<a id="a{n}" href="https://claude.ai/new?q={urllib.parse.quote(prompt)}">'
                       f'&#10022; Ask AI</a>')
            parts.append(f'<p class="open"><a id="v{n}" href="{vscode}">&#8599; VS Code</a>&#8195;&#8195;'
                         f'<a id="k{n}" href="{clion}">&#8599; CLion</a>{ask}</p>')
            ids.setdefault("links", {})[f"v{n}"] = vscode
            ids["links"][f"k{n}"] = clion
            if ASK_AI["on"]:
                ids["links"][f"a{n}"] = ("https://claude.ai/new?q=" + urllib.parse.quote(
                    f"I'm reading {ASK_AI['book']}. This is a code snippet. Explain it to me, and the context it's in, "
                    f"in the book. Keep your answer concise, and answer any questions I have.\n\n{content}"))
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
            shown = width if for_pdf else round(width * 1.6)  # Screens are denser than the page: draw pictures larger
            parts.append(f'<img src="{name}" width="{shown}"/>')
        elif kind == "chapnum":
            parts.append(f'<p class="chapnum">{html.escape(content)}</p>')
        elif kind == "toc":
            toc.extend(content)
        elif kind.startswith(("epigraph", "attrib")):
            base, _, where = kind.partition(":")
            style = (f"text-align: right; margin-right: {float(where[1:]) * 100:.1f}%" if where.startswith("r") else
                     "text-align: center" if where == "c" else
                     f"margin-left: {float(where) * 100:.1f}%" if where else "")
            parts.append(f'<p class="{base}"{f" style={chr(34)}{style}{chr(34)}" if style else ""}>'
                         f'{segments_html(content, counter).replace(chr(0x2028), "<br/>")}</p>')
        elif kind in ("h1", "h2", "h3"):
            ids["head"] = ids.get("head", 0) + 1
            title = "".join(t for t, _ in content).strip()
            ids.setdefault("heads", {})[f"h{ids['head']}"] = (int(kind[1]), title)
            parts.append(f'<{kind} id="h{ids["head"]}">{segments_html(content, counter)}</{kind}>')
        elif kind == "li":
            parts.append(f'<ul class="body"><li>{segments_html(content, counter)}</li></ul>')
        elif kind == "table":
            rows_html = "".join("<tr>" + "".join(f"<td>{segments_html(cell, counter, pills=False)}</td>" for cell in row) + "</tr>"
                                for row in content["rows"])
            cap = (f'<tr><th colspan="{max(len(r) for r in content["rows"])}">{segments_html(content["caption"], counter, pills=False)}</th></tr>'
                   if content["caption"] else "")
            cols = "".join(f'<col width="{w}%"/>' for w in content.get("widths", []))
            parts.append(f'<table class="data">{cols}{cap}{rows_html}</table>')
        elif kind.startswith("li:"):
            parts.append(f'<table class="nl"><tr><td class="mk">{html.escape(kind[3:])}</td>'
                         f'<td class="tx">{segments_html(content, counter)}</td></tr></table>')
        else:
            parts.append(f"<p>{segments_html(content, counter)}</p>")
    flush_toc()
    return "\n".join(parts)


# ---------------------------------------------------------------- reading order

def page_figures(page):
    """Diagrams and pictures on the page, as rectangles (merged when they touch)."""
    # Underlines under link text are drawings too; they belong to the sentence, not to any diagram
    words = [fitz.Rect(w[:4]) for w in page.get_text("words")]

    def underline(r):
        return r.height < 2 and r.width < 200 and any(
            abs(w.y1 - r.y0) < 4 and w.x0 - 2 <= r.x0 and r.x1 <= w.x1 + 2 for w in words)
    rects = [fitz.Rect(d["rect"].x0 - 0.5, d["rect"].y0 - 0.5, d["rect"].x1 + 0.5, d["rect"].y1 + 0.5)  # Lines have no height
             for d in page.get_drawings() if max(d["rect"].width, d["rect"].height) > 8 and not underline(d["rect"])]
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
    while changed:  # Keep merging until no two pieces of a diagram are left apart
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


def page_table(page, rect, rows):
    """A ruled box with lines of text inside is a table: rebuild it as cells, code kept as code."""
    for d in page.get_drawings():
        if not rect.intersects(d["rect"]) or max(d["rect"].width, d["rect"].height) <= 8:
            continue
        for item in d["items"]:
            if item[0] != "l":
                return None  # Curves, boxes, images: a picture, not a table
            a, b = item[1], item[2]
            if abs(a.x - b.x) > 1 and abs(a.y - b.y) > 1:
                return None  # A diagonal line: a diagram
    inside = [r for r in rows if rect.y0 - 2 <= r["base"] <= rect.y1 + 2]
    if len(inside) < 3:
        return None
    size = statistics.median(r["size"] for r in inside)
    lines = []
    for r in inside:
        runs, previous = [], None
        for c in r["visible"]:
            if previous is None or c["x0"] - previous["x1"] > size * 0.9:
                runs.append([])
            runs[-1].append(c)
            previous = c
        lines.append((r, runs))
    caption = None
    if lines and len(lines[0][1]) == 1:
        r, runs = lines[0]
        middle = (runs[0][0]["x0"] + runs[0][-1]["x1"]) / 2
        if abs(middle - (rect.x0 + rect.x1) / 2) < rect.width * 0.1:
            caption = prose_segments({"visible": runs[0]})
            lines = lines[1:]
    starts = sorted(run[0]["x0"] for _r, runs in lines for run in runs)
    columns = []
    for x in starts:
        if not columns or x - columns[-1][-1] > size * 1.5:
            columns.append([x])
        else:
            columns[-1].append(x)
    edges = [min(c) - 2 for c in columns if len(c) >= max(2, len(lines) // 4)] or [rect.x0]
    table = []
    for _r, runs in lines:
        cells = [[] for _ in edges]
        for run in runs:
            col = max([k for k, e in enumerate(edges) if run[0]["x0"] >= e] or [0])
            cells[col].extend(run)
        row_cells = []
        for c in cells:
            segs = [list(x) for x in prose_segments({"visible": c})] if c else []
            for k in range(1, len(segs) - 1):  # "copy(), find()": the separators belong to the code run
                if segs[k][1] != "code" and segs[k - 1][1] == segs[k + 1][1] == "code" and not segs[k][0].strip(" ,;/|"):
                    segs[k][1] = "code"
            merged = []
            for t, k in segs:
                if merged and merged[-1][1] == k:
                    merged[-1] = (merged[-1][0] + t, k)
                else:
                    merged.append((t, k))
            row_cells.append(merged)
        table.append(row_cells)
    bounds = edges[1:] + [rect.x1]
    widths = [max(5, round(100 * (b - e) / max(rect.width, 1))) for e, b in zip(edges, bounds)]
    return {"caption": caption, "rows": table, "widths": widths}


def prose_segments(row):
    """A line of prose as (text, kind) pieces: kind is text, code or em. Spaces come from the gaps."""
    segments, previous = [], None
    for c in row["visible"]:
        kind = "code" if c["code"] else ("em" if c["italic"] else "text")
        if previous is not None and (c["x0"] - previous["x1"] > c["size"] * 0.2 or c.get("space_before")):
            space_kind = "code" if (kind == "code" and segments[-1][1] == "code") else (
                kind if kind == segments[-1][1] else "text")
            segments.append([" ", space_kind])
        if segments and segments[-1][1] == kind:
            segments[-1][0] += c["c"]
        else:
            segments.append([c["c"], kind])
        previous = c
    for k in range(1, len(segments) - 1):  # "enum class": a plain space between two code words is part of the code
        if (segments[k][1] != "code" and not segments[k][0].strip() and len(segments[k][0]) <= 2
                and segments[k - 1][1] == segments[k + 1][1] == "code"):
            segments[k][1] = "code"
    merged = []
    for text, kind in segments:
        if merged and merged[-1][1] == kind:
            merged[-1][0] += text
        else:
            merged.append([text, kind])
    out = []
    for t, k in merged:  # "Vector." with the full stop in code type: the stop ends the sentence, not the code
        if k == "code" and len(t) > 1 and t[-1] in ".," and not t.endswith("..."):
            out += [(t[:-1], k), (t[-1], "text")]
        else:
            out.append((t, k))
    return out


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
    prose = [r for r in rows if not r["is_code"]] or rows
    col_left = min((r["x0"] for r in prose), default=0)
    col_right = max(max((r["visible"][-1]["x1"] for r in prose), default=0), page.rect.width - col_left)
    col_width = max(col_right - col_left, 1)

    def placed(kind, row):
        """Where the line sits in the original column: left, centred, or set in from the left by a share of the width."""
        indent = row["x0"] - col_left
        gap = col_right - row["visible"][-1]["x1"]
        if indent < col_width * 0.06:
            return kind
        if abs(indent - gap) < col_width * 0.06:
            return kind + ":c"
        return f"{kind}:{indent / col_width:.3f}"

    def flush():
        if paragraph:
            joined = []
            for line in paragraph:
                last_word = joined[-1][0].rstrip("-").split(" ")[-1] if joined else ""
                if (joined and joined[-1][0].endswith("-") and line and line[0][0][:1].islower()
                        and last_word[:1].islower()):
                    # A word split across lines joins up; a real hyphen after a capital stays (Windows-based)
                    joined[-1] = (joined[-1][0][:-1], joined[-1][1])
                elif joined:
                    joined.append((" ", "text"))
                joined.extend(line)
            items.append((("li" if bullet[0] is True else "li:" + bullet[0]) if bullet[0] else "p", joined))
            paragraph.clear()
            bullet[0] = False

    # Contents pages in ebooks have no page numbers: every entry is a link instead. When most lines on a page are
    # links into the book, each line is a contents entry pointing where its link points (Programming: Principles
    # and Practice taught this).
    jumps = [l for l in page.get_links() if l.get("kind") == fitz.LINK_GOTO and l.get("page", -1) >= 0]

    def link_for(row):
        for l in jumps:
            r = l["from"]
            if r.y0 - 3 <= row["base"] <= r.y1 + 3 and r.x0 - 3 <= row["x0"] <= r.x1:
                return l
        return None
    text_rows = [r for r in rows if r["base"] > height * 0.04]
    linked = [r for r in text_rows if link_for(r)]
    if len(linked) >= 3 and len(linked) >= 0.7 * len(text_rows):
        book_doc, last, indents = page.parent, None, {}
        for row in rows:
            text = "".join(t for t, _ in prose_segments(row)).strip()
            link = link_for(row)
            if not link or not text:
                if text and text.lower() in ("contents", "table of contents"):
                    items.append(("h1", [(text, "text")]))
                continue
            target = book_doc[link["page"]].get_label() or str(link["page"] + 1)
            # A printed contents line may also carry dot leaders and its page number: the link says where it goes
            text = re.sub(r"[\s.…]*(?:\d+|[ivxlcdm]+)$", "", text).strip() if re.search(r"(?:\.\s?){4,}|\s(\d+|[ivxlcdm]+)$", text) else text
            text = re.sub(r"(?:[\s.]){4,}.*$", "", text).strip(" .")
            if not text:
                continue
            numbered = re.match(r"^([0-9A-Z]+(?:\.\d+)+)\s", text)
            if text.startswith("Part "):
                level = 0
            elif numbered:
                level = numbered.group(1).count(".") + 1
            elif re.match(r"^(Chapter|Appendix)\s|^\d+\s+\S", text) or not last:
                level = 1  # "Chapter 2 Hello, World!", "Appendix A", or "2 User-Defined Types"
            else:
                # An unnumbered entry takes the level of entries at the same indent on this page; failing that, one
                # level under the entry it is indented beneath
                same = [lv for x, lv in indents.items() if abs(x - row["x0"]) < 3]
                level = same[0] if same else (min(4, last[1] + 1) if row["x0"] > last[0] + 3 else last[1])
            indents.setdefault(round(row["x0"]), level)
            last = (row["x0"], level)
            items.append(("tocline", (text, target, level)))
        return items

    leaders = re.compile(r"(?:\.\s?){4,}")  # Dot leaders, packed (....) or spaced (. . . .)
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
            continue  # Labels inside a diagram are part of its picture
        if row["base"] in block_at:
            flush()
            items.append(("code", format_code(block_as_text(block_at[row["base"]]))))
            last_base = None
            continue
        if row["is_code"]:
            continue
        if row["size"] < body_size * 2 and (row["base"] < height * 0.07 or row["base"] > height * 0.95):
            continue  # Running heads and page numbers
        segments = prose_segments(row)
        text = "".join(t for t, _ in segments).strip()
        if not text:
            continue
        if row["size"] >= body_size * 2.5 and len(text) <= 3:
            flush()
            items.append(("chapnum", text))
            continue
        opener = any(k == "chapnum" for k, _ in items)
        numbered = re.match(r"^(\[\d+\]|\d{1,3}\.)\s+(?=\S)", text)
        if numbered and not row["bold"] and not re.match(r"^\d+\.\d", text):  # [1] Advice-style numbered points: one item each, number hanging
            flush()
            mark = numbered.group(1)
            bullet[0] = mark
            seen, after = "", []
            for c in row["visible"]:
                if len(seen) < len(mark):
                    seen += c["c"]
                else:
                    after.append(c)
            bullet_x[0] = after[0]["x0"] if after else row["x0"]
            first = "".join(t for t, _ in segments)
            cut = len(first) - len(first.lstrip()) + len(numbered.group(0))
            trimmed, left = [], cut
            for t, k in segments:
                if left >= len(t):
                    left -= len(t)
                    continue
                trimmed.append((t[left:], k))
                left = 0
            paragraph.append(trimmed)
            last_base = row["base"]
            continue
        if not opener and text.startswith("•"):  # A bullet in running text starts a list item
            flush()
            bullet[0] = True
            after = [c for c in row["visible"] if c["c"] != "\u2022"]
            bullet_x[0] = after[0]["x0"] if after else row["x0"]
            segments = [(t.lstrip("• ") if i == 0 else t, k) for i, (t, k) in enumerate(segments)]
            paragraph.append(segments)
            last_base = row["base"]
            continue
        if items and items[-1][0] == "toc" and "•" not in text and row["size"] < body_size * 1.15:
            items[-1][1][-1] = items[-1][1][-1] + [(": ", "text")] + segments  # Sub-sections of the entry above, code kept
            continue
        if "•" in text:  # The list of sections on a chapter's opening page
            flush()
            entries = [[(e.strip(" ;"), "text")] for e in text.split("•") if e.strip(" ;")]
            if items and items[-1][0] == "toc":
                items[-1] = ("toc", items[-1][1] + entries)
            else:
                items.append(("toc", entries))
            continue
        if row["size"] >= body_size * 1.15 and row["bold"]:
            flush()
            # The book's own numbering says how deep a heading is (1.2 is a section, 1.2.1 a subsection); without a
            # Number, its size against the body text decides. A 13 pt heading over 10 pt text is a section.
            number = re.match(r"\s*(\d+(?:\.\d+)+)\s", text)
            if row["size"] >= body_size * 1.8:
                level = "h1"
            elif number:
                level = "h2" if number.group(1).count(".") == 1 else "h3"
            else:
                level = "h2" if row["size"] >= body_size * 1.25 else "h3"
            items.append((level, segments))
            after_title = level == "h1"
            last_base = None
            continue
        if after_title and items and items[-1][0].startswith("epigraph") and text.lstrip().startswith(("–", "—", "-", "―")):
            # The quote's author, anchored by its right edge as in the book, so it can't run off the page
            gap = max(0.0, col_right - row["visible"][-1]["x1"]) / col_width
            items.append((f"attrib:r{gap:.3f}", segments))
            after_title = False
            continue
        if after_title and all(k == "em" or not t.strip() for t, k in segments):
            # Where the quote starts, pulled left just enough that its longest line still fits in the new type
            width = (row["visible"][-1]["x1"] - row["x0"]) / col_width
            margin = max(0.0, min((row["x0"] - col_left) / col_width, 1 - width * 1.3 - 0.02))
            if items and items[-1][0].startswith("epigraph"):
                before = float(items[-1][0].partition(":")[2] or 0)
                items[-1] = (f"epigraph:{min(before, margin):.3f}",
                             items[-1][1] + [("\u2028", "text")] + segments)  # Keep the book's line break
            else:
                items.append((f"epigraph:{margin:.3f}", segments))
            continue
        after_title = False
        if last_base is not None and row["base"] - last_base > row["size"] * 1.9:
            flush()
        elif bullet[0] and row["x0"] < bullet_x[0] - 3:
            flush()  # Back at the margin: the list item is over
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


CHUNK = 150  # Pages typeset at a time: a 2,000-page book in one go grows past what a PDF in memory can hold


def render_pdf(book, pages, theme_name, fonts, figure_images, path):
    """Typeset each book page as one PDF page, then draw rounded code boxes and code pills behind the text.
    Long books are set in parts of CHUNK pages, each compressed on disk, then joined into one file."""
    t = THEMES[theme_name]
    archive = fitz.Archive()
    for role, data in fonts.items():
        archive.add(data, role + ".font")
    for folder in {os.path.dirname(p) for p, _w in figure_images.values()}:
        archive.add(folder)
    css = font_face_css(fonts, inline=False) + "\n" + style_css(theme_name, True)
    figures = {k: (k, v[1]) for k, v in figure_images.items()}
    label_index = {}
    for i, (_index, number, *_rest) in enumerate(pages):
        label_index.setdefault(number.lower(), i)
    outline, jumps, parts = [], [], []
    work = tempfile.mkdtemp(prefix="parser-pdf-")
    try:
        for start in range(0, len(pages), CHUNK):
            part_path = os.path.join(work, f"part{start:06d}.pdf")
            writer = fitz.DocumentWriter(part_path)
            decorations = []
            for index, number, items, links, local_paths in pages[start:start + CHUNK]:
                source = book[index].rect
                width, margin = source.width + 80, 48
                ids = {}
                body = page_body(number, items, theme_name, list(links), figures, True, ids)
                # Measure, then lay out on a page exactly that tall
                story = fitz.Story(html=body, user_css=css, archive=archive)
                _more, filled = story.place(fitz.Rect(margin, margin, width - margin, 14000))
                height = min(14400, max(source.height, fitz.Rect(filled).y1 + margin))  # 14,400 pt: a PDF's limit
                story = fitz.Story(html=body, user_css=css, archive=archive)
                device = writer.begin_page(fitz.Rect(0, 0, width, height))
                story.place(fitz.Rect(margin, margin, width - margin, height))
                found = []
                story.element_positions(lambda p: found.append((p.id, fitz.Rect(p.rect))) if p.id else None)
                story.draw(device)
                writer.end_page()
                decorations.append((found, ids, local_paths))
            writer.close()
            doc = fitz.open(part_path)
            for offset, (page, (found, ids, local_paths)) in enumerate(zip(doc, decorations)):
                page_no = start + offset
                links = ids.get("links", {})
                for element_id, (level, title) in ids.get("heads", {}).items():
                    numbered = re.match(r"^(\d+(?:\.\d+)*)\s", title)
                    if numbered:  # 3.2.1 is a third-level entry, whatever its type size
                        level = numbered.group(1).count(".") + 1
                    if title:
                        outline.append([level, title, page_no + 1])
                # A code pill can come back as one rectangle per word ("enum", "class"): join the pieces on each line
                # So "enum class" is one pill. Pieces on different lines stay separate, as the text really wraps there.
                joined, rest = {}, []
                for element_id, rect in found:
                    if element_id.startswith("i") and element_id[1:].isdigit():
                        pieces = joined.setdefault(element_id, [])
                        for k, other in enumerate(pieces):
                            if abs(other.y0 - rect.y0) < 2 and abs(other.y1 - rect.y1) < 2:
                                pieces[k] = fitz.Rect(other) | rect
                                break
                        else:
                            pieces.append(fitz.Rect(rect))
                    else:
                        rest.append((element_id, rect))
                found = rest + [(element_id, r) for element_id, pieces in joined.items() for r in pieces]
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
                        pill = fitz.Rect(rect.x0 - 2.5, rect.y0 + 0.5, rect.x1 + 2.5, rect.y1 + 0.5)
                        page.draw_rect(pill, color=hex_to_rgb(t["inline_line"]), fill=hex_to_rgb(t["inline_bg"]), width=0.5,
                                       radius=min(0.3, 4 / max(pill.height, 1)), overlay=False)
                    elif element_id.startswith("t") and element_id[1:].isdigit():
                        target = ids.get("toclinks", {}).get(element_id, "").lower()
                        if target in label_index:  # Contents entries jump to their page
                            row = fitz.Rect(rect.x0, rect.y0, page.rect.width - 48, rect.y1)
                            jumps.append((page_no, row, label_index[target]))  # Added once the whole book is joined
                    elif element_id[0] == "a" and element_id[1:].isdigit():
                        pill = fitz.Rect(rect.x0 - 5, rect.y0 - 1, rect.x1 + 5, rect.y1 + 2)
                        page.draw_rect(pill, color=None, fill=hex_to_rgb(t["pill"]), radius=0.45, overlay=False)
                        page.insert_link({"kind": fitz.LINK_URI, "from": pill, "uri": links[element_id]})
                    elif element_id[0] in "vk" and element_id[1:].isdigit():
                        pill = fitz.Rect(rect.x0 - 5, rect.y0 - 1, rect.x1 + 5, rect.y1 + 2)
                        page.draw_rect(pill, color=None, fill=hex_to_rgb(t["pill"]), radius=0.45, overlay=False)
                        # Preview won't open app links (vscode://), so the PDF opens the example file itself
                        target = local_paths[int(element_id[1:]) - 1]
                        page.insert_link({"kind": fitz.LINK_URI, "from": pill,
                                          "uri": ("file://" + urllib.parse.quote(target)) if element_id[0] == "v"
                                          else links[element_id]})
                if t["page"]:  # Drawn last so it ends up beneath everything else
                    page.draw_rect(page.rect, color=None, fill=hex_to_rgb(t["page"]), overlay=False)
            packed = part_path.replace(".pdf", "z.pdf")
            doc.save(packed, garbage=3, deflate=True)
            doc.close()
            os.remove(part_path)
            parts.append(packed)
            progress(f"Setting {theme_name}", min(start + CHUNK, len(pages)), len(pages))
        doc = fitz.open()
        for packed in parts:
            with fitz.open(packed) as part:
                doc.insert_pdf(part)
        merged_jumps = {}  # One link per contents line (the layout reports a line word by word)
        for page_no, row, target in jumps:
            key = (page_no, round(row.y0), target)
            merged_jumps[key] = fitz.Rect(merged_jumps[key]) | row if key in merged_jumps else fitz.Rect(row)
        for (page_no, _y, target), row in merged_jumps.items():
            doc[page_no].insert_link({"kind": fitz.LINK_GOTO, "from": row, "page": target, "to": fitz.Point(0, 0)})
        if outline:  # The sidebar in Preview: every chapter and section, clickable
            top = min(level for level, _t, _p in outline)
            fixed, last = [], top - 1
            for level, title, page_no in outline:
                level = min(level - top + 1, last + 1)
                fixed.append([level, title, page_no]); last = level
            doc.set_toc(fixed)
        # The book's own page numbers (i, ii, ... 1, 2, ...) show in Preview's page box and Go to Page
        try:
            labels = [number for _i, number, _items, _links, _paths in pages]
            rules, k = [], 0
            while k < len(labels):
                start = k
                rules.append({"startpage": k, "prefix": labels[k], "style": "", "firstpagenum": 1})
                k += 1
                if labels[start].isdigit():
                    while k < len(labels) and labels[k].isdigit() and int(labels[k]) == int(labels[k - 1]) + 1:
                        k += 1
                    rules[-1].update(prefix="", style="D", firstpagenum=int(labels[start]))
                elif re.fullmatch(r"[ivxlcdm]+", labels[start]):
                    roman = lambda v: sum((1 if c == "i" else 5 if c == "v" else 10 if c == "x" else 50 if c == "l"
                                           else 100 if c == "c" else 500 if c == "d" else 1000) * (
                        -1 if j + 1 < len(v) and "ivxlcdm".index(c) < "ivxlcdm".index(v[j + 1]) else 1)
                        for j, c in enumerate(v))
                    while (k < len(labels) and re.fullmatch(r"[ivxlcdm]+", labels[k])
                           and roman(labels[k]) == roman(labels[k - 1]) + 1):
                        k += 1
                    rules[-1].update(prefix="", style="r", firstpagenum=roman(labels[start]))
            doc.set_page_labels(rules)
        except Exception:
            pass  # Labels are a convenience; never fail a book over them
        doc.save(path, garbage=3, deflate=True)
    finally:
        shutil.rmtree(work, ignore_errors=True)


WEB_FONTS = {"W-Inter": "inter", "W-Plex": "ibm-plex-sans", "W-Atkinson": "atkinson-hyperlegible",
             "W-Literata": "literata", "W-SourceSerif": "source-serif-4", "W-Newsreader": "newsreader",
             "W-Garamond": "eb-garamond"}


def web_fonts():
    """The reading fonts on the menu, carried inside the page so every one works on any device, offline."""
    folder = os.path.join(os.path.dirname(os.path.realpath(__file__)), "fonts", "web")
    out = []
    for family, stem in WEB_FONTS.items():
        for weight in ("400", "600", "700"):
            for style in ("normal", "italic"):
                path = os.path.join(folder, f"{stem}-latin-{weight}-{style}.woff2")
                if os.path.exists(path) and not (weight == "700" and os.path.exists(path.replace("-700-", "-600-"))):
                    data = base64.b64encode(open(path, "rb").read()).decode()
                    out.append(f"@font-face{{font-family:'{family}';font-weight:{weight};font-style:{style};"
                               f"font-display:swap;src:url(data:font/woff2;base64,{data}) format('woff2')}}")
    return "\n".join(out)


def mark_svg():
    """The *Parser++; mark for the reading bar, with its word in the page's text colour."""
    path = os.path.join(os.path.dirname(os.path.realpath(__file__)), "logo", "parserpp-mark-dark.svg")
    if not os.path.exists(path):
        return '<span style="font: italic 22px Georgia, serif">*Parser++;</span>'
    svg = open(path, encoding="utf-8").read()
    svg = re.sub(r'<rect width="100%" height="100%"[^>]*/>', "", svg)
    svg = re.sub(r'(<svg[^>]*?) width="\d+" height="\d+"', r'\1', svg, count=1)
    return svg.replace("#F0F6FC", "currentColor").replace("#E6EDF3", "currentColor")


CODE_VARS = {"keyword": "k", "type": "t", "function": "f", "variable": "v", "string": "s", "number": "n",
             "comment": "c", "operator": "o", "preprocessor": "pp", "text": "x"}


def theme_vars(t):
    p = t["palette"]
    out = [f"--bg:{t['page'] or '#FFFFFF'}", f"--text:{t['text']}", f"--muted:{t['muted']}", f"--head:{t['heading']}",
           f"--box:{t['box']}", f"--line:{t['box_line']}", f"--inline:{t['inline_bg']}", f"--inlineline:{t['inline_line']}", f"--inlinetext:{t['inline_text']}", f"--pill:{t['pill']}",
           f"--pilltext:{t['pill_text']}", f"--ln:{p['lines']}"]
    out += [f"--{v}:{p[role]}" for role, v in CODE_VARS.items()]
    out += [f"--b{i}:{c}" for i, c in enumerate(p["brackets"])]
    return ";".join(out)


def write_html(pages, path, title, theme_name, fonts, figure_images):
    """One page to read on any screen: the book's page numbers, a bar that follows you, adjustable type, light or dark."""
    t = THEMES[theme_name]
    emc = theme_name == "emc"
    css = font_face_css(fonts, inline=True) + "\n" + style_css(theme_name, False)
    class LazyImages(dict):
        """Each picture is read and encoded only when its page is written."""
        def __getitem__(self, key):
            path_, width = figure_images[key]
            with open(path_, "rb") as fh:
                kind = "jpeg" if path_.endswith(".jpg") else "png"
                return f"data:image/{kind};base64," + base64.b64encode(fh.read()).decode(), width

        def __contains__(self, key):
            return key in figure_images
    images = LazyImages()
    ids = {}
    html_px = round(THEMES["light"]["size"] * 1.9)  # 11 pt on the page reads as 21 px on screen
    roles = "".join(f".r-{role}{{color:var(--{v})}}" for role, v in CODE_VARS.items())
    start = "dark" if theme_name == "dark" else "light"
    page_html = f"""<!DOCTYPE html>
<html lang="en" data-theme="{start}"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<style>
{css}
:root{{{theme_vars(THEMES['light'])};--fs:{html_px}px;--lh:{t['line_height']}}}
[data-theme=dark]{{{theme_vars(THEMES['dark'])}}}
{'' if emc else roles + '.br0{color:var(--b0)}.br1{color:var(--b1)}.br2{color:var(--b2)}.ln{color:var(--ln)}'}
html{{background:var(--bg)}}
body{{margin:0;background:var(--bg);color:var(--text);font-size:var(--fs);line-height:var(--lh)}}
main{{max-width:var(--w,44rem);margin:0 auto;padding:0 1.2rem 4rem}}
{'' if emc else 'h1,h2,h3{color:var(--head)} pre{background:var(--box);border:1px solid var(--line)} code{background:var(--inline);color:var(--inlinetext);border:1px solid var(--inlineline);padding:.1em .4em;border-radius:5px} .open a,.open button{background:var(--pill);color:var(--pilltext)} table.tocl a{color:var(--text)}'}
.tc{{color:var(--inlinetext)}} table.data{{font-size:calc(var(--fs) * .85)}}
pre{{overflow-x:auto;font-size:calc(var(--fs) * .82);line-height:1.6;margin-top:1.6em}}
code{{font-size:.82em}}
main,main p,main li,main td,main h1,main h2,main h3{{font-family:var(--font,DMSans),DMSans,sans-serif}}
{web_fonts()}
pre{{margin-left:-1.1em;margin-right:2.2em}} .open{{margin-right:2.2em}}
.bar select{{font:inherit;color:var(--text);background:var(--box,#f3f3f3);border:1px solid var(--line,#ddd);border-radius:6px;padding:.2rem .3rem}}
p,li{{font-size:var(--fs);line-height:var(--lh);text-align:justify;hyphens:auto;-webkit-hyphens:auto}}
main p,main li{{margin:0 0 .85em}}
main h1{{margin:2em 0 .55em}} main h2{{margin:1.9em 0 .6em}} main h3{{margin:1.6em 0 .5em}}
main h1,main h2,main h3{{line-height:1.2;letter-spacing:-.01em;scroll-margin-top:5rem;break-after:avoid}}
main h2+p,main h3+p,main h1+p{{margin-top:0}}
pre{{padding:1em 1.1em;border-radius:10px}}
img{{display:block;margin:1.4em auto;height:auto}}
table.data{{width:100%}} table.data td{{padding:.35em .9em .35em 0}}
.open{{margin:.4em 2.2em 1.6em 0}}
@media (max-width:640px){{main{{padding:0 .9rem 3rem}} .barin{{padding:.5rem .9rem}} pre{{border-radius:8px;margin-left:-.5em;margin-right:.5em}} .open{{margin-right:.5em}}}}
.page{{color:var(--muted);font:600 .75rem -apple-system,sans-serif;text-align:right;border-top:1px solid var(--line,#ddd);
       margin-top:1.6rem;padding:.3rem 0;scroll-margin-top:5.5rem}}
.bar{{position:sticky;top:0;z-index:5;background:var(--bg);border-bottom:1px solid var(--line,#ddd);margin-bottom:1rem;
      font:500 13px/1.2 -apple-system,BlinkMacSystemFont,'Helvetica Neue',sans-serif;color:var(--muted)}}
.barin{{max-width:72rem;margin:0 auto;padding:.55rem 1.2rem;display:flex;flex-wrap:wrap;align-items:center;gap:.45rem .7rem}}
.bar a.home{{color:var(--text);display:flex;align-items:center}}
.bar a.home svg{{height:24px;width:auto;display:block}}
.bar .crumbs{{display:flex;align-items:center;gap:.4rem;min-width:0;flex:1 1 12rem}}
.bar .crumbs b{{color:var(--text);font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:min(26rem,45vw)}}
.bar .crumbs span{{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:16rem}}
.bar input{{font:inherit;color:var(--text);background:var(--box,#f3f3f3);border:1px solid var(--line,#ddd);border-radius:6px;
           padding:.25rem .45rem}}
.bar input[name=n]{{width:3.6rem}} .bar input[type=search]{{width:7rem}}
.bar input[type=range]{{width:4rem;padding:0;accent-color:var(--muted)}}
.bar button{{font:inherit;color:var(--text);background:var(--box,#f3f3f3);border:1px solid var(--line,#ddd);border-radius:6px;
            padding:.25rem .6rem;cursor:pointer}}
.bar label{{display:flex;align-items:center;gap:.3rem}}
.bar .sep{{opacity:.5}}
.hit{{outline:3px solid #d29922;outline-offset:3px;border-radius:3px}}
.ln{{user-select:none;-webkit-user-select:none}}
pre[contenteditable]{{outline:none}} pre[contenteditable]:focus{{box-shadow:0 0 0 2px var(--line)}}
.open button{{font:11px Code,Menlo,monospace;border:0;padding:3px 8px;border-radius:10px;margin-left:6px;cursor:pointer}}
img{{max-width:100%}}
</style></head><body>
<div class="bar"><div class="barin">
  <a class="home" href="https://paradoxica.co.uk" aria-label="Parser, by ★★★★★ × PARADOX">{mark_svg()}</a>
  <div class="crumbs"><b>{html.escape(title)}</b><span class="sep">/</span><span id="chap"></span><span class="sep" id="chapsep">/</span>
    <form id="go" style="display:flex;gap:.3rem;align-items:center">Page <input name="n" inputmode="text" aria-label="Go to page"><button>Go</button></form>
  </div>
  <input type="search" id="find" placeholder="Search" aria-label="Search">
  <label>Aa <input type="range" id="fs" min="14" max="32" step="1" value="{html_px}" aria-label="Font size"></label>
  <label>&#8597; <input type="range" id="lh" min="1.1" max="2.4" step="0.05" value="{t['line_height']}" aria-label="Line height"></label>
  <label>&#8596; <input type="range" id="wd" min="28" max="80" step="1" value="44" aria-label="Text width"></label>
  <select id="ff" aria-label="Font">
    <option value="DMSans">DM Sans</option>
    <option value="W-Inter">Inter</option>
    <option value="W-Plex">IBM Plex Sans</option>
    <option value="W-Atkinson">Atkinson Hyperlegible</option>
    <option value="W-Literata">Literata</option>
    <option value="W-SourceSerif">Source Serif</option>
    <option value="W-Newsreader">Newsreader</option>
    <option value="W-Garamond">EB Garamond</option>
    <option value="Code">Code (mono)</option>
  </select>
  {'' if emc else '<button id="theme" aria-label="Light or dark">Dark</button>'}
</div></div>
<main>
\x00PAGES\x00
</main>
<script>
const root = document.documentElement;
const store = (() => {{ try {{ localStorage.setItem('_p', '1'); return localStorage; }} catch (e) {{ return null; }} }})();
const get = (k, d) => (store && store.getItem('parser:' + k)) || d, put = (k, v) => store && store.setItem('parser:' + k, v);
// Type size, line height and theme, remembered
const fs = document.getElementById('fs'), lh = document.getElementById('lh'), th = document.getElementById('theme');
// Whatever is at the top of the screen stays there while the text reflows (sliders, width, font)
const anchored = change => {{
  const probe = document.elementFromPoint(window.innerWidth / 2, 110);
  const el = probe && probe.closest('main > *');
  const before = el ? el.getBoundingClientRect().top : 0;
  change();
  if (el) window.scrollBy(0, el.getBoundingClientRect().top - before);
}};
const apply = () => anchored(() => {{ root.style.setProperty('--fs', fs.value + 'px'); root.style.setProperty('--lh', lh.value); }});
fs.value = get('fs', fs.value); lh.value = get('lh', lh.value); apply();
fs.oninput = () => {{ apply(); put('fs', fs.value); }}; lh.oninput = () => {{ apply(); put('lh', lh.value); }};
// Text width and typeface, remembered too
const wd = document.getElementById('wd'), ff = document.getElementById('ff');
const shape = () => anchored(() => {{ root.style.setProperty('--w', wd.value + 'rem'); root.style.setProperty('--font', ff.value); }});
wd.value = get('wd', wd.value); ff.value = get('ff', ff.value); shape();
wd.oninput = () => {{ shape(); put('wd', wd.value); }}; ff.onchange = () => {{ shape(); put('ff', ff.value); }};
if (th) {{
  const setTheme = m => {{ root.dataset.theme = m; th.textContent = m === 'dark' ? 'Light' : 'Dark'; }};
  setTheme(get('theme', root.dataset.theme));
  th.onclick = () => {{ const m = root.dataset.theme === 'dark' ? 'light' : 'dark'; setTheme(m); put('theme', m); }};
}}
// Chapter and page follow the scroll
const marks = [...document.querySelectorAll('.page')], chapters = [...document.querySelectorAll('h1')];
const go = document.getElementById('go'), chap = document.getElementById('chap');
const track = () => {{
  const y = window.scrollY + 90;
  let page = marks[0], ch = null;
  for (const m of marks) {{ if (m.offsetTop <= y) page = m; else break; }}
  for (const h of chapters) {{ if (h.offsetTop <= y) ch = h; else break; }}
  if (page && document.activeElement !== go.n) go.n.value = page.dataset.page;
  chap.textContent = ch ? ch.textContent : ''; chap.hidden = document.getElementById('chapsep').hidden = !ch;
}};
addEventListener('scroll', track, {{ passive: true }}); track();
go.onsubmit = e => {{ e.preventDefault(); const el = document.getElementById('p' + go.n.value.trim().toLowerCase()) ||
  document.getElementById('p' + go.n.value.trim()); if (el) el.scrollIntoView(); go.n.blur(); }};
// Search: Enter jumps to the next match below where you are
const find = document.getElementById('find');
const blocks = () => [...document.querySelectorAll('h1,h2,h3,p,li,pre,td')].filter(el => !el.closest('.bar'));
find.onkeydown = e => {{
  if (e.key !== 'Enter') return;
  const q = find.value.trim().toLowerCase(); if (!q) return;
  const all = blocks(), y = window.scrollY + 100;
  const next = all.find(el => el.getBoundingClientRect().top + window.scrollY > y + 4 && el.textContent.toLowerCase().includes(q))
            || all.find(el => el.textContent.toLowerCase().includes(q));
  document.querySelectorAll('.hit').forEach(el => el.classList.remove('hit'));
  if (next) {{ next.classList.add('hit'); next.scrollIntoView({{ block: 'center' }}); }}
}};
// Every code example can be edited in place; Copy and Save leave the line numbers out
const code = pre => {{ const c = pre.cloneNode(true); c.querySelectorAll('.ln').forEach(n => n.remove()); return c.textContent; }};
document.querySelectorAll('pre[id]').forEach(pre => {{
  pre.contentEditable = 'true'; pre.spellcheck = false;
  const key = 'code:' + document.title + ':' + pre.id;
  const kept = get(key, ''); if (kept) pre.innerHTML = kept;
  pre.querySelectorAll('.ln').forEach(n => n.contentEditable = 'false');
  pre.addEventListener('input', () => put(key, pre.innerHTML));
  const bar = pre.nextElementSibling; if (!bar) return;
  const copy = document.createElement('button'); copy.textContent = 'Copy';
  copy.onclick = () => navigator.clipboard.writeText(code(pre)).then(() => {{ copy.textContent = 'Copied'; setTimeout(() => copy.textContent = 'Copy', 1200); }});
  const save = document.createElement('button'); save.textContent = 'Save .cpp';
  save.onclick = () => {{ const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([code(pre)], {{ type: 'text/plain' }}));
    a.download = pre.id + '.cpp'; a.click(); }};
  const reset = document.createElement('button'); reset.textContent = 'Reset';
  reset.onclick = () => {{ if (store) store.removeItem('parser:' + key); location.reload(); }};
  bar.append(copy, save, reset);
}});
</script>
</body></html>"""
    head, tail = page_html.split("\x00PAGES\x00")
    with open(path, "w", encoding="utf-8") as f:  # Written page by page, so a huge book never sits in memory whole
        f.write(head)
        for index, number, items, links, _paths in pages:
            f.write(f'<div class="page" id="p{html.escape(number)}" data-page="{html.escape(number)}">'
                    f'{html.escape(number)}</div>\n')
            f.write(page_body(number, items, theme_name, list(links), images, False, ids) + "\n")
        f.write(tail)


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
                out.append("\n".join("- " + "".join(f"`{t}`" if k == "code" else t for t, k in e) for e in content) + "\n")
            elif kind == "table":
                cell = lambda segs: "".join(f"`{t}`" if k == "code" else t for t, k in segs).strip().replace("|", "\\|")
                width = max(len(r) for r in content["rows"])
                if content["caption"]:
                    out.append(f"**{cell(content['caption'])}**\n")
                out.append("| " + " | ".join(cell(c) for c in content["rows"][0]) + " |")
                out.append("|" + " --- |" * width)
                out += ["| " + " | ".join(cell(c) for c in r) + " |" for r in content["rows"][1:]]
                out.append("")
            elif kind == "tocline":
                title, target, level = content
                out.append(("" if level == 1 else "  ") + f"- [{title}](#page-{target}) {target}")
            else:
                text = "".join(f"`{t}`" if k == "code" else (f"*{t.strip()}* " if k == "em" else t)
                               for t, k in content).strip()
                text = text.replace("\u2028", " ")
                prefix = ("> " if kind.startswith(("epigraph", "attrib")) else
                          "- " + kind[3:] + " " if kind.startswith("li:") else "")
                out.append(prefix + {"h1": "# ", "h2": "## ", "h3": "### ", "li": "- "}.get(kind, "") + text + "\n")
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
    """A folder named after the book, in the folder you ran parser from."""
    return os.path.join(os.getcwd(), name)


ASK_AI = {"on": True, "book": ""}  # The Ask AI button under each example; parser --no-ask-ai turns it off




TTY = sys.stdout.isatty() and os.environ.get("NO_COLOR") is None
COLOURS = {"green": "38;2;63;185;80", "blue": "38;2;121;192;255", "grey": "38;2;125;133;144",
           "pink": "38;2;255;123;114", "white": "1;38;2;230;237;243", "violet": "38;2;210;168;255"}


def paint(text, colour):
    return f"\033[{COLOURS[colour]}m{text}\033[0m" if TTY else text


def progress(label, done, total):
    """One line that fills as the book is read."""
    if not TTY:
        return
    width = 28
    filled = round(width * done / max(total, 1))
    bar = paint("━" * filled, "blue") + paint("━" * (width - filled), "grey")
    print(f"\r\033[K  {label} {bar} {paint(f'{done}/{total}', 'grey')}", end="", flush=True)


def finished(out_dir, editions):
    """Where everything went, read back from the disk: only files that really exist are listed, with their sizes."""
    def size(path):
        n = os.path.getsize(path)
        return f"{n / 1e6:.1f} MB" if n >= 1e6 else f"{max(1, round(n / 1e3))} KB"
    home = os.path.expanduser("~")
    shown = "~" + out_dir[len(home):] if out_dir.startswith(home) else out_dir
    order = {"pdf": 0, "html": 1, "md": 2}
    branches = []
    for folder in editions + ["code"]:
        path = os.path.join(out_dir, folder)
        if not os.path.isdir(path):
            continue
        files = sorted((f for f in os.listdir(path) if os.path.isfile(os.path.join(path, f))),
                       key=lambda f: (order.get(f.rsplit(".", 1)[-1], 9), f))
        if folder == "code":
            cpp = [f for f in files if f.endswith(".cpp")]
            total = sum(os.path.getsize(os.path.join(path, f)) for f in cpp)
            if cpp:
                branches.append((folder, [(f"{len(cpp)} examples (.cpp)", f"{max(1, round(total / 1e3))} KB")]))
        elif files:
            branches.append((folder, [(f, size(os.path.join(path, f))) for f in files]))
    if not branches:
        print(paint("  Nothing was written.", "pink"))
        return
    width = max(len(f) for _, fs in branches for f, _ in fs)
    lines = ["", f"  {paint('*Parser++;', 'pink')}  {paint('Finished: you can find your files here:', 'white')}", "",
             f"  {paint(shown + '/', 'blue')}"]
    for i, (folder, files) in enumerate(branches):
        last = i == len(branches) - 1
        lines.append(f"  {paint('└── ' if last else '├── ', 'grey')}{paint(folder + '/', 'violet')}")
        for j, (f, bytes_) in enumerate(files):
            stem = "    " if last else "│   "
            twig = "└── " if j == len(files) - 1 else "├── "
            colour = {"pdf": "pink", "html": "blue", "md": "green"}.get(f.rsplit(".", 1)[-1], "grey")
            lines.append(f"  {paint(stem + twig, 'grey')}{paint(f.ljust(width), colour)}  {paint(bytes_, 'grey')}")
    lines.append("")
    print("\n".join(lines))


def main():
    here = os.path.dirname(os.path.realpath(__file__))
    S = argparse.SUPPRESS  # Working options kept out of the help, so it stays short
    parser = argparse.ArgumentParser(
        prog="parser", description="Makes any PDF readable, code especially.",
        epilog="Writes light and dark .pdf .html .md to ./<book>/.",
        formatter_class=lambda prog: argparse.HelpFormatter(prog, max_help_position=30))
    parser.add_argument("pdf", metavar="book.pdf", help="The PDF to parse")
    parser.add_argument("-fontSize", type=float, default=11.0, dest="font_size", metavar="PT",
                        help="Text size (default: 11)")
    parser.add_argument("-lineHeight", type=float, default=1.5, dest="line_height", metavar="N",
                        help="Line spacing (default: 1.5)")
    parser.add_argument("-ask", choices=["on", "off"], default="on",
                        help="Ask AI button under each example (default: on)")
    parser.add_argument("-o", dest="out", metavar="FOLDER", help="Save somewhere else")
    parser.add_argument("--font-size", type=float, dest="font_size", help=S)
    parser.add_argument("--line-height", type=float, dest="line_height", help=S)
    parser.add_argument("-p", "--pages", help=S)
    parser.add_argument("-e", "--editions", default="light,dark", help=S)
    parser.add_argument("--emc", help=S)
    parser.add_argument("--no-html", action="store_true", help=S)
    parser.add_argument("--open", action="store_true", help=S)
    parser.add_argument("--email", help=S)
    parser.add_argument("--no-ask-ai", action="store_true", help=S)
    parser.add_argument("--detect", choices=["either", "colour", "font"], default="either", help=S)
    if len(sys.argv) == 1 or sys.argv[1] == "help":
        parser.print_help()
        return
    args = parser.parse_args()

    ASK_AI.update(on=args.ask == "on" and not args.no_ask_ai, book=os.path.splitext(os.path.basename(args.pdf))[0])
    if not 6 <= args.font_size <= 24:
        sys.exit("parser: -fontSize works between 6 and 24 (points); 11 is the default.")
    if not 1.0 <= args.line_height <= 3.0:
        sys.exit("parser: -lineHeight works between 1.0 and 3.0; 1.5 is the default.")
    global WRAP
    WRAP = int(66 * 9.6 / round(args.font_size * 0.915, 2))  # Characters that fit in the code panel at this size
    for name_ in ("light", "dark"):  # Code keeps its proportion to the text
        THEMES[name_].update(size=args.font_size, line_height=args.line_height,
                             code_size=round(args.font_size * 0.915, 2))
    if not os.path.isfile(args.pdf) and os.path.isfile(args.pdf + ".pdf"):
        args.pdf += ".pdf"  # "parser ATourofC++" finds ATourofC++.pdf
    if not os.path.isfile(args.pdf):
        sys.exit(f"parser: no PDF called {args.pdf!r} here ({os.getcwd()}).")
    try:
        book = fitz.open(args.pdf)
    except Exception:
        sys.exit(f"parser: {args.pdf!r} isn't a PDF Parser can open.")
    title = (book.metadata or {}).get("title", "").strip()
    if title and len(title) < 120 and not title.lower().endswith((".pdf", ".doc", ".indd")):
        ASK_AI["book"] = title
    fonts = load_fonts(args.emc, os.path.join(here, "fonts"))
    name = os.path.splitext(os.path.basename(args.pdf))[0]
    out_dir = os.path.abspath(os.path.expanduser(args.out or default_out(args.pdf, name)))
    code_dir = os.path.join(out_dir, "code")
    os.makedirs(code_dir, exist_ok=True)
    if not args.pages:  # A full run replaces the examples from any earlier run, so the folder matches this book
        for old in os.listdir(code_dir):
            if re.fullmatch(r"p[\w]+-\d+\.cpp", old):
                os.remove(os.path.join(code_dir, old))
    wanted = [e.strip() for e in args.editions.split(",") if e.strip()]
    if args.emc and "emc" not in wanted:
        wanted.append("emc")
    if "emc" in wanted and "serif" not in fonts:
        print("The emc edition needs --emc with your Effective Modern C++ PDF; skipping it.")
        wanted.remove("emc")

    indices = list(parse_pages(args.pages, len(book)))

    def analyse(index):
        rows = page_rows(book[index], args.detect)
        # Ebook leftovers that mean nothing on a page ("Click here to view code image" sits above every example)
        rows = [r for r in rows if not "".join(c["c"] for c in r["visible"]).lower().startswith(EBOOK_JUNK)]
        figures = page_figures(book[index])
        previous = None
        for r in rows:  # "• Resource Management" then "unique_ptr, shared_ptr" in code type: still the list, not a code block
            text = "".join(c["c"] for c in r["visible"])
            if r["is_code"] and text.startswith("•"):  # "• list" set in code type is still a list entry
                r["is_code"], r["toc_cont"] = False, True
            elif (r["is_code"] and previous is not None and r["base"] - previous["base"] < r["size"] * 2.2
                    and ("•" in "".join(c["c"] for c in previous["visible"]) or previous.get("toc_cont"))
                    and len(text) < 90 and "{" not in text and not text.rstrip().endswith((";", "}"))):
                r["is_code"], r["toc_cont"] = False, True
            previous = r
        for k, f in enumerate(figures):  # Labels beside a diagram (p:, v:) belong in its picture
            for r in rows:
                if f.y0 - 2 <= r["base"] <= f.y1 + 2 and len(r["visible"]) < 12:
                    for c in r["visible"]:
                        figures[k] = fitz.Rect(figures[k]) | fitz.Rect(c["x0"], c["y0"], c["x1"], c["y1"])
        tables = {k: t for k, f in enumerate(figures) if (t := page_table(book[index], f, rows))}
        blocks = code_blocks([r for r in rows if not any(f.y0 - 2 <= r["base"] <= f.y1 + 2 for f in figures)])
        return rows, tables, blocks, figures

    # The body text size, from up to 120 pages spread through the book: enough to know it, without holding
    # Every page in memory (a 2,000-page book would need gigabytes).
    step = max(1, len(indices) // 120)
    sizes = [r["size"] for index in indices[::step] for r in page_rows(book[index], args.detect) if not r["is_code"]]
    body_size = statistics.median(sizes) if sizes else 10

    figure_dir = tempfile.mkdtemp(prefix="parser-figures-")  # Pictures wait on disk, not in memory
    atexit.register(shutil.rmtree, figure_dir, ignore_errors=True)
    pages, figure_images, examples = [], {}, 0
    for index in indices:
        rows, tables, blocks, figures = analyse(index)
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
            elif kind == "fig" and content in tables:
                final.append(("table", tables[content]))
            elif kind == "fig":
                rect = figures[content]
                page = book[index]
                photo = any(fitz.Rect(r).intersects(rect) for img in page.get_images(full=True)
                            for r in page.get_image_rects(img[0]))
                # Photographs as JPEG, line drawings as PNG; the same picture used again (an icon) is stored once
                pix = page.get_pixmap(dpi=160 if photo else 200, clip=rect)
                data = pix.tobytes("jpg", jpg_quality=82) if photo else pix.tobytes("png")
                key = hashlib.sha1(data).hexdigest()[:16] + (".jpg" if photo else ".png")
                if key not in figure_images:
                    with open(os.path.join(figure_dir, key), "wb") as fh:
                        fh.write(data)
                    figure_images[key] = (os.path.join(figure_dir, key), round(rect.width))
                final.append((kind, key))
            else:
                final.append((kind, content))
        pages.append((index, number, final, links, paths))
        progress("Reading", len(pages), len(indices))
    print()

    for theme_name in wanted:  # Parser/<book>/light/<book>.pdf, .html, .md (and dark/, emc/)
        folder = os.path.join(out_dir, theme_name)
        os.makedirs(folder, exist_ok=True)
        render_pdf(book, pages, theme_name, fonts, figure_images, os.path.join(folder, f"{name}.pdf"))
        if not args.no_html:
            write_html(pages, os.path.join(folder, f"{name}.html"), ASK_AI["book"], theme_name, fonts, figure_images)
        write_markdown(pages, os.path.join(folder, f"{name}.md"))
        print(f"\r\033[K  {paint('✓', 'green')} {theme_name.capitalize()} edition" if TTY
              else f"{theme_name.capitalize()} edition", flush=True)
    finished(out_dir, wanted)
    if args.email:
        files = [os.path.join(out_dir, e, f"{name}.{ext}") for e in wanted for ext in ("pdf", "html")]
        email_files(args.email, f"{name}, set by Parser", files)
    if args.open and shutil.which("open"):
        subprocess.run(["open", out_dir])


if __name__ == "__main__":
    main()
