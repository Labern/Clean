"""Syntax highlighting for the guide: C++, CMake, and terminal sessions.

Colours follow VS Code's GitHub Dark theme with bracket-pair colours switched on,
the look the owner uses. This module only decides what each piece of text IS
(keyword, type, function, ...); the colours themselves are in the page's CSS.
"""

from __future__ import annotations

import html
import re

KEYWORDS = frozenset("""alignof auto bool break case catch char class const constexpr continue default delete do
double else enum explicit extern false float for friend if inline int long namespace new noexcept nullptr operator
private protected public return short signed sizeof static static_assert static_cast struct switch template this
throw true try typedef typename union unsigned using virtual void volatile while""".split())

CPP = re.compile(r"""
    (?P<comment>//[^\n]*)
  | (?P<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')
  | (?P<directive>^[ \t]*\#[ \t]*\w+)
  | (?P<number>\b\d[\d']*(?:\.\d+)?\b)
  | (?P<word>[A-Za-z_]\w*)
  | (?P<scope>::)
  | (?P<bracket>[()\[\]{}])
  | (?P<op>->|[-+*/%=!<>&|^~?:]+)
""", re.M | re.X)


def tokens(source: str) -> list[tuple[str | None, str]]:
    """Cuts C++ into (kind, text) pieces. Every character of the source is in exactly one piece."""
    out: list[tuple[str | None, str]] = []
    at = depth = 0
    after_std = False          # the previous word was std, so the next name belongs to the library
    include = False            # we are on an #include line, where <vector> is a file name
    for match in CPP.finditer(source):
        if match.start() < at:      # inside an #include's <file>, already emitted whole
            continue
        if match.start() > at:
            gap = source[at:match.start()]
            out.append((None, gap))
            if "\n" in gap:
                include = False
        kind, text = match.lastgroup, match.group()
        if kind == "directive":
            include = text.strip().endswith("include")
            kind = "kw"
        elif include and kind == "op" and text == "<":
            end = source.find(">", match.start())
            text = source[match.start():end + 1]
            kind = "string"
            out.append((kind, text))
            at = end + 1
            include = False
            continue
        elif kind == "word":
            follows_call = source[match.end():match.end() + 1] == "("
            if text in KEYWORDS:
                kind = "kw"
            elif text == "std":
                kind = None
            elif text[0].isupper() or text.endswith("_t"):
                kind = "ty"
            elif follows_call:
                kind = "fn"
            elif after_std:
                kind = "ty"
            else:
                kind = None
        elif kind == "scope":
            kind = None
        elif kind == "bracket":
            if text in "([{":
                kind = f"b{depth % 3}"
                depth += 1
            else:
                depth = max(0, depth - 1)
                kind = f"b{depth % 3}"
        after_std = (match.lastgroup == "word" and text == "std") or (after_std and match.lastgroup == "scope")
        out.append((kind, text))
        at = match.end()
    out.append((None, source[at:]))
    return [(kind, text) for kind, text in out if text]


def cpp(source: str) -> str:
    """C++ as HTML spans."""
    return "".join(f'<span class="{kind}">{html.escape(text, quote=False)}</span>' if kind
                   else html.escape(text, quote=False) for kind, text in tokens(source))


CMAKE = re.compile(r"(?P<comment>\#[^\n]*)|(?P<string>\"[^\"\n]*\")|(?P<number>\$\{\w+\})|(?P<fn>\b[a-z_]+(?=\())"
                   r"|(?P<kw>\b(?:PUBLIC|PRIVATE|INTERFACE|STATIC|ON|OFF|AND|NOT|CACHE|PATH|QUIET|NAME|COMMAND|VERSION|LANGUAGES|CXX)\b)"
                   r"|(?P<ty>(?<![\w/])-[-\w=,+]+)|(?P<b0>[()])")

SHELL = re.compile(r"(?P<comment>\((?:Ctrl|you |read |and |the |send )[^)\n]*\))"
                   r"|(?P<number>(?<![\w/.])--?[A-Za-z][\w=+,-]*)"
                   r"|(?P<kw>\b(?:ACCEPTED|REJECTED|TRADE|CANCELLED|CANCEL_REJECTED|DEPOSITED|ERROR)\b)"
                   r"|(?P<fn>\b(?:SYMBOL|DEPOSIT|BUY|SELL|CANCEL|BOOK|ACCOUNT)\b)"
                   r"|(?P<ty>\b(?:LAST|VOLUME|BIDS|ASKS|MARKET|IOC|GBP|PEN|MIS|RAN|BIG)\b)"
                   r"|(?P<string>\"[^\"\n]*\")")


MAKE = re.compile(r"(?P<comment>\#[^\n]*)|(?P<number>\$[@<^]|\$\([^)\n]*\))|(?P<fn>^[\w.%/-]+(?=:(?!=)))"
                  r"|(?P<kw>^[A-Z_]+(?=\s*:?=)|^-include\b)|(?P<ty>(?<![\w/.])-[-\w=+,]+)", re.M)


def _paint(pattern: re.Pattern, escaped: str) -> str:
    return pattern.sub(lambda m: f'<span class="{m.lastgroup}">{m.group()}</span>', escaped)


def cmake(source: str) -> str:
    return _paint(CMAKE, html.escape(source, quote=False))


def make(source: str) -> str:
    """A Makefile. The escaping is done per token, because $< is one of them."""
    out, at = [], 0
    for match in MAKE.finditer(source):
        out.append(html.escape(source[at:match.start()], quote=False))
        out.append(f'<span class="{match.lastgroup}">{html.escape(match.group(), quote=False)}</span>')
        at = match.end()
    return "".join(out) + html.escape(source[at:], quote=False)


def shell_fragment(fragment: str) -> str:
    """Highlights the text of an HTML fragment (a terminal session), leaving its tags alone."""
    pieces = re.split(r"(<[^>]+>|&\w+;)", fragment)
    return "".join(piece if piece.startswith(("<", "&")) else _paint(SHELL, piece) for piece in pieces)


def inline(raw: str) -> str:
    """Code inside a sentence: a protocol line is painted as one, anything else as C++."""
    looks_like_shell = raw.startswith(("-", "python3 ", "clang", "cmake ", "brew ", "mkdir ", "code ", "make", "ctest ", "rm ", "cp ",
                                       "git ", "meson ", "bazel ", "./configure", "build/", "autoreconf", "otool ", "ar ", "$")) or "/" in raw and " " not in raw
    if looks_like_shell or re.fullmatch(r"[A-Z_]{3,}( .*)?", raw):
        return _paint(SHELL, html.escape(raw, quote=False))
    return cpp(raw)


JSON = re.compile(r'(?P<ty>"[^"\n]*"(?=\s*:))|(?P<string>"[^"\n]*")|(?P<number>\b\d+\b)|(?P<kw>\b(?:true|false|null)\b)|(?P<b0>[{}\[\]])')


def json(source: str) -> str:
    return _paint(JSON, html.escape(source, quote=False))
