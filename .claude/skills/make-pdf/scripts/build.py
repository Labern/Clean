#!/usr/bin/env python3
"""make-pdf: one guide folder in, one PDF out, in the OrderBook look.

    python3 build.py <guide-folder>          Check everything, then write the PDF
    python3 build.py <guide-folder> check    Check only

The guide folder holds guide.txt (the text, in the markup described in reference/markup.md) and
sources.tsv (key, title, address, separated by tabs). The build writes <file>.pdf beside them, every
listing into code/, and its working files into out/.

The model writes guide.txt. This script owns the look and the checks. Nothing in the look is to be
changed from a guide: white on black, DM Sans, a white rule under each heading, colour only inside code.
"""
import base64, html, pathlib, re, shutil, subprocess, sys

SKILL = pathlib.Path(__file__).resolve().parent.parent
ASSETS = SKILL / "assets"
TAG = re.compile(r"\s*@@([a-z0-9+]+)\s*$")
ANSI = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")

# How each language is checked. "build" compiles then runs the result; "run" runs the file directly.
LANGS = {
    "cpp":    {"ext": "cpp",   "build": ["clang++", "-std=c++20", "-Wall", "-Wextra"]},
    "c":      {"ext": "c",     "build": ["clang", "-std=c17", "-Wall", "-Wextra"]},
    "swift":  {"ext": "swift", "build": ["swiftc"]},
    "python": {"ext": "py",    "run": ["python3"]},
    "ruby":   {"ext": "rb",    "run": ["ruby"]},
    "js":     {"ext": "mjs",   "run": ["node"]},
    "sh":     {"ext": "sh",    "run": ["bash"]},
}
SLASH_COMMENT = {"cpp", "c", "swift", "js", "javascript", "java", "rust", "go"}
HASH_COMMENT = {"python", "ruby", "sh", "bash", "yaml", "toml"}

problems, warnings = [], []


def stop(message):
    """One plain line for an ordinary mistake. Never a traceback."""
    print(message)
    sys.exit(1)


# ---------------------------------------------------------------- reading guide.txt
def parse(text):
    lines = text.split("\n")
    head, i = {}, 0
    while i < len(lines) and lines[i].strip():
        if ":" not in lines[i]:
            stop(f"guide.txt line {i + 1}: the top of the file is 'key: value' lines, then one blank line.")
        k, v = lines[i].split(":", 1)
        head.setdefault(k.strip(), []).append(v.strip())
        i += 1
    parts, cur = [], None

    def until_end(i):
        j, buf = i + 1, []
        while j < len(lines) and lines[j].rstrip() != "@end":
            buf.append(lines[j]); j += 1
        if j >= len(lines):
            stop(f"guide.txt line {i + 1}: this block has no @end.")
        return "\n".join(buf).strip("\n"), j + 1

    def para(i):
        buf = []
        while i < len(lines) and lines[i].strip() and not lines[i].startswith(("@", "# ", "## ", "### ", "- ", "> ")) and not re.match(r"\d+\. ", lines[i]):
            buf.append(lines[i].strip()); i += 1
        return " ".join(buf), i

    def items(i, pattern):
        got = []
        while i < len(lines) and re.match(pattern, lines[i]):
            got.append(re.sub(pattern, "", lines[i], count=1).strip()); i += 1
        return got, i

    while i < len(lines):
        l = lines[i]
        if l.startswith("# "):
            cur = {"title": l[2:].strip(), "blocks": [], "line": i + 1}; parts.append(cur); i += 1
            continue
        if not l.strip():
            i += 1; continue
        if cur is None:
            stop(f"guide.txt line {i + 1}: text before the first '# Part title'.")
        add = cur["blocks"].append
        if l.startswith("## "):
            add(("sec", l[3:].strip(), i + 1)); i += 1
        elif l.startswith("### "):
            add(("sub", l[4:].strip())); i += 1
        elif l.startswith("> "):
            add(("lede", l[2:].strip())); i += 1
        elif l.startswith("- "):
            got, i = items(i, r"- "); add(("list", got))
        elif re.match(r"\d+\. ", l):
            got, i = items(i, r"\d+\. "); add(("steps", got))
        elif l.startswith("@prog "):
            w = l.split(); code, i = until_end(i)
            if len(w) < 3:
                stop(f"guide.txt line {i}: @prog needs a name and a language, as in '@prog bowl cpp'.")
            add(("prog", w[1], w[2], w[3:], code))
        elif l.startswith("@file "):
            w = l.split(); code, i = until_end(i)
            add(("prog", re.sub(r"[^A-Za-z0-9_.-]", "_", w[1]), w[2] if len(w) > 2 else "text", ["norun", "isfile", "show=" + w[1]] + w[3:], code))
        elif l.startswith("@type"):
            body, i = until_end(i); add(("said", l[5:].strip() or "You type", body))
        elif l.startswith("@report"):
            body, i = until_end(i); add(("said", l[7:].strip() or "What it printed", body))
        elif l.startswith("@run "):
            add(("run", l[5:].strip(), i + 1)); i += 1
        elif l.startswith("@table"):
            body, i = until_end(i)
            add(("table", [[c.strip() for c in r.split("|")] for r in body.split("\n") if r.strip()]))
        elif l.startswith("@fig"):
            body, i = until_end(i); add(("fig", body))
        elif l.startswith("@note "):
            tags = l.split()[1]; text, i = para(i + 1); add(("note", tags, text))
        elif l.startswith("@card "):
            title = l[6:].strip(); text, i = para(i + 1); add(("card", title, text))
        elif l.startswith("@watch"):
            got, i = items(i + 1, r"- "); add(("watch", got))
        elif l.startswith("@fine"):
            first = l[5:].strip(); rest, i = para(i + 1)
            add(("fine", (first + " " + rest).strip()))
        elif l.startswith("@sources"):
            add(("sources", l.split()[1:], i + 1)); i += 1
        elif l.startswith("@"):
            stop(f"guide.txt line {i + 1}: unknown instruction '{l.split()[0]}'. See reference/markup.md.")
        else:
            text, i = para(i); add(("p", text))
    return head, parts


def one(head, key, default=""):
    return head.get(key, [default])[0]


# ---------------------------------------------------------------- listings: tags, files, running
def split_tags(code):
    """Return (clean lines, tag -> [0-based line indexes])."""
    clean, tags = [], {}
    for n, raw in enumerate(code.split("\n")):
        m = TAG.search(raw)
        if m:
            for t in m.group(1).split("+"):
                tags.setdefault(t, []).append(n)
            raw = raw[:m.start()]
        clean.append(raw.rstrip())
    return clean, tags


def opt(opts, name):
    for o in opts:
        if o.startswith(name + "="):
            return o[len(name) + 1:]
    return None


def make_listings(guide, parts):
    """Write every listing into code/, compile and run the ones that can be, keep what they printed."""
    code_dir, work = guide / "code", guide / "out" / "work"
    code_dir.mkdir(exist_ok=True); work.mkdir(parents=True, exist_ok=True)
    made, seen = {}, set()
    for part in parts:
        for b in part["blocks"]:
            if b[0] != "prog":
                continue
            _, name, lang, opts, code = b
            if name in seen:
                problems.append(f"two listings are both called '{name}'. Each needs its own name.")
            seen.add(name)
            lines, tags = split_tags(code)
            info = LANGS.get(lang, {})
            # A file shown in a guide is saved under a flat name, so that an example of a settings or skill
            # file is never picked up as a real one by the tools that look for those paths.
            fname = name.lstrip(".") if "isfile" in opts else f"{name}.{info.get('ext', lang)}"
            target = code_dir / fname
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text("\n".join(lines) + "\n")
            entry = {"lines": lines, "tags": tags, "lang": lang, "opts": opts, "file": fname, "out": "", "ran": False}
            made[name] = entry
            if "norun" in opts or "fragment" in opts:
                continue
            if not info:
                problems.append(f"listing '{name}': this builder cannot run '{lang}'. Mark it norun and follow it with @fine saying how it was checked.")
                continue
            if "build" in info:
                cmd = list(info["build"])
                if lang == "cpp" and "gxx23" in opts:
                    cmd = ["g++", "-std=c++23", "-Wall", "-Wextra"]
                if lang == "cpp" and "threads" in opts:
                    cmd = ["g++", "-std=c++20", "-pthread", "-Wall", "-Wextra"]
                if not shutil.which(cmd[0]):
                    problems.append(f"listing '{name}': {cmd[0]} is not installed here, so it cannot be compiled. Install it, or mark the listing norun and say so with @fine.")
                    continue
                r = subprocess.run(cmd + [str(target), "-o", str(work / name)], capture_output=True, text=True)
                if r.returncode != 0 or (r.stderr.strip() and "warns" not in opts):
                    problems.append(f"listing '{name}' did not compile cleanly:\n{r.stderr[:1500]}")
                    if r.returncode != 0:
                        continue
                run = [str(work / name)]
            else:
                if not shutil.which(info["run"][0]):
                    problems.append(f"listing '{name}': {info['run'][0]} is not installed here, so it cannot be run.")
                    continue
                run = info["run"] + [str(target)]
            try:
                x = subprocess.run(run, capture_output=True, text=True, timeout=20, cwd=str(work))
            except subprocess.TimeoutExpired:
                problems.append(f"listing '{name}' ran for more than 20 seconds."); continue
            entry["out"] = ANSI.sub("", x.stdout + (("\n[error stream]\n" + x.stderr) if x.stderr.strip() else "")).rstrip("\n")
            entry["ran"] = True
            if x.returncode != 0 and "fails" not in opts:
                problems.append(f"listing '{name}' ended with exit code {x.returncode}: {x.stderr[:300]}")
    return made


def run_command(cmd, cwd):
    try:
        x = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=300, cwd=str(cwd))
    except subprocess.TimeoutExpired:
        problems.append(f"@run {cmd}: ran for more than five minutes."); return ""
    if x.returncode != 0:
        problems.append(f"@run {cmd}: exit code {x.returncode}. {x.stderr[:300]}")
    return ANSI.sub("", x.stdout + x.stderr).rstrip("\n")


# ---------------------------------------------------------------- small markup and highlighting
def md(text):
    """`code`, **bold**, *italic*, [words](address). Everything else is escaped."""
    kept = []
    def stash(m):
        kept.append(f"<code>{html.escape(m.group(1))}</code>"); return f"\x00{len(kept) - 1}\x00"
    t = re.sub(r"`([^`]+)`", stash, text)
    t = html.escape(t, quote=False)
    t = re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)", r'<a href="\2">\1</a>', t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    t = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<i>\1</i>", t)
    return re.sub(r"\x00(\d+)\x00", lambda m: kept[int(m.group(1))], t)


def hl_lines(lines, lang, plain=False):
    if plain or lang in ("text", "txt", "prompt"):
        return [html.escape(l) for l in lines]
    from pygments import highlight
    from pygments.formatters import HtmlFormatter
    from pygments.lexers import get_lexer_by_name
    from pygments.util import ClassNotFound
    try:
        lexer = get_lexer_by_name({"js": "javascript", "sh": "bash"}.get(lang, lang), stripnl=False, ensurenl=False)
    except ClassNotFound:
        return [html.escape(l) for l in lines]
    got = highlight("\n".join(lines), lexer, HtmlFormatter(nowrap=True)).split("\n")
    return (got + [""] * len(lines))[:len(lines)]


def line_ref(idx):
    n = [i + 1 for i in idx]
    if len(n) == 1:
        return f"line {n[0]}"
    if n == list(range(n[0], n[-1] + 1)):
        return f"lines {n[0]} to {n[-1]}"
    return "lines " + ", ".join(str(x) for x in n)


def dedent(ls):
    pad = min((len(l) - len(l.lstrip()) for l in ls if l.strip()), default=0)
    return [l[pad:] for l in ls]


# ---------------------------------------------------------------- the look
def css():
    from pygments.formatters import HtmlFormatter
    gh = HtmlFormatter(style="github-dark").get_style_defs(".gh")
    gh = "\n".join(l for l in gh.split("\n") if l.startswith(".gh ") and not l.startswith(".gh {")).replace("font-style: italic", "font-style: normal")
    font = base64.b64encode((ASSETS / "DMSans.woff2").read_bytes()).decode()
    face = '@font-face{font-family:"DM Sans";font-weight:100 1000;src:url(data:font/woff2;base64,' + font + ') format("woff2")}'
    return face + gh + """
@page { size: A4; margin: 15mm 13mm 17mm 13mm; }
* { box-sizing: border-box; }
html { background: #000; }
body { margin: 0; color: #D0D1D2; font: 400 10.2pt/1.6 "DM Sans", "Helvetica Neue", Arial, sans-serif; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
b, strong { color: #fff; font-weight: 600; } i, em { font-style: italic; }
a { color: inherit; text-decoration: underline; text-decoration-thickness: .5pt; text-underline-offset: 2pt; }
p { margin: 0 0 7pt; max-width: 165mm; }
code, pre, .mono { font-family: Menlo, "DejaVu Sans Mono", monospace; font-variant-ligatures: none; }
code { font-size: .84em; color: #E6EDF3; background: #161B22; box-shadow: inset 0 0 0 .6pt #30363D; padding: .1em .38em; border-radius: 3pt; -webkit-box-decoration-break: clone; box-decoration-break: clone; }
h1 { font-size: 46pt; line-height: 1; font-weight: 500; letter-spacing: -.02em; color: #fff; margin: 0 0 12pt; }
h1 span { color: #8E8E8E; }
h2 { font-size: 20pt; line-height: 1.12; font-weight: 500; letter-spacing: -.02em; color: #fff; margin: 0 0 13pt; padding-bottom: 8pt; border-bottom: .8pt solid #fff; display: flex; align-items: baseline; gap: 10pt; break-after: avoid; }
h2::before { content: attr(data-n); font: 500 7.6pt Menlo, "DejaVu Sans Mono", monospace; color: #8E8E8E; letter-spacing: .04em; }
h3 { font-size: 13.2pt; font-weight: 500; letter-spacing: -.01em; color: #fff; margin: 20pt 0 6pt; break-after: avoid; }
h3.deep { margin-top: 26pt; padding-top: 12pt; border-top: .6pt solid #2A2A2A; }
h4 { font-size: 10.6pt; font-weight: 600; color: #fff; margin: 12pt 0 4pt; break-after: avoid; }
h5 { font-size: 7.4pt; font-weight: 600; letter-spacing: .07em; text-transform: uppercase; color: #8E8E8E; margin: 12pt 0 4pt; break-after: avoid; }
section { break-before: page; }
.lede { font-size: 12.1pt; line-height: 1.5; max-width: 150mm; margin-bottom: 10pt; }
ul, ol { margin: 0 0 9pt; padding-left: 13pt; } li { margin-bottom: 3.5pt; max-width: 165mm; }
.cols { display: grid; gap: 8pt; margin: 9pt 0 5pt; break-inside: avoid; } .cols.c3 { grid-template-columns: 1fr 1fr 1fr; } .cols.c2 { grid-template-columns: 1fr 1fr; } .cols.c1 { grid-template-columns: 1fr; }
.card { border: .6pt solid #2A2A2A; border-radius: 8pt; padding: 10pt 11pt 5pt; break-inside: avoid; }
.card h5 { margin-top: 0; } .card p { font-size: 9.4pt; line-height: 1.5; }
pre.code { background: #0D1117; border: .6pt solid #30363D; border-radius: 6pt; padding: 8pt 10pt; margin: 6pt 0 9pt; font-size: 7.8pt; line-height: 1.52; color: #E6EDF3; white-space: pre-wrap; word-break: break-word; }
pre.code .ln { display: block; padding-left: 26pt; text-indent: -26pt; }
pre.code .ln i { display: inline-block; width: 17pt; margin-right: 9pt; text-align: right; color: #6E7681; font-style: normal; text-indent: 0; }
.fname { font: 400 7.2pt Menlo, "DejaVu Sans Mono", monospace; color: #8E8E8E; margin: 8pt 0 -3pt; break-after: avoid; }
pre.said { background: #0D1117; border: .6pt solid #30363D; border-radius: 6pt; padding: 7pt 10pt; margin: 3pt 0 9pt; font-size: 7.8pt; line-height: 1.5; color: #E6EDF3; white-space: pre-wrap; word-break: break-word; break-inside: avoid; }
table { border-collapse: collapse; width: 100%; margin: 6pt 0 11pt; }
td { text-align: left; padding: 7pt 10pt 5pt 0; border-bottom: .6pt solid #2A2A2A; vertical-align: top; }
tr { break-inside: avoid; } tr:first-child td { border-top: .6pt solid #fff; }
td.l { width: 45%; } td.l pre { margin: 0 0 2pt; font-size: 7.4pt; line-height: 1.5; background: none; color: #E6EDF3; white-space: pre-wrap; word-break: break-word; }
td.l .ref { font: 400 6.6pt Menlo, "DejaVu Sans Mono", monospace; color: #8E8E8E; margin-bottom: 2pt; }
td.r p { font-size: 9.6pt; line-height: 1.5; margin-bottom: 3pt; }
td.n { width: 20pt; font: 500 12pt "DM Sans"; color: #fff; }
table.grid td { font-size: 9.4pt; line-height: 1.45; padding-right: 12pt; } table.grid tr:first-child td { color: #fff; font-weight: 600; }
.toc { columns: 2; column-gap: 20pt; margin-top: 8pt; } .toc div { display: flex; gap: 9pt; padding: 5.5pt 0; border-bottom: .6pt solid #2A2A2A; break-inside: avoid; color: #fff; }
.toc span { font: 500 7.4pt Menlo, "DejaVu Sans Mono", monospace; color: #8E8E8E; padding-top: 2pt; }
.fig { margin: 8pt 0 11pt; padding: 10pt 12pt; border: .6pt solid #2A2A2A; border-radius: 8pt; break-inside: avoid; } .fig svg { max-width: 100%; height: auto; }
svg text { font-family: Menlo, "DejaVu Sans Mono", monospace; }
section.cover { break-before: auto; height: 262mm; display: flex; flex-direction: column; justify-content: center; }
.cover .logo { width: 58mm; margin-bottom: 26mm; } .cover .logo svg { width: 100%; height: auto; display: block; }
.cover .lede { max-width: 120mm; }
.stats { display: grid; grid-template-columns: 1fr 1fr; gap: 12pt 20pt; border-top: .6pt solid #2A2A2A; margin-top: 60mm; padding-top: 12pt; max-width: 130mm; }
.stats b { display: block; font-size: 15pt; font-weight: 500; } .stats span { font-size: 8.6pt; color: #8E8E8E; }
.fine { font-size: 8.6pt; color: #8E8E8E; }
.keep { break-inside: avoid; }
.cite { break-before: avoid; }
"""


def listing_html(entry):
    marked = hl_lines(entry["lines"], entry["lang"], "plain" in entry["opts"])
    body = "".join(f'<span class="ln"><i>{n + 1}</i>{h or " "}</span>' for n, h in enumerate(marked))
    shown = opt(entry["opts"], "show") or entry["file"]
    block = f'<div class="fname">{html.escape(shown)}</div><pre class="code gh">{body}</pre>'
    # A listing that fits on a page is never split across two.
    return f'<div class="keep">{block}</div>' if len(entry["lines"]) <= 60 else block


def said(text, title):
    return f'<h5>{html.escape(title)}</h5><pre class="said">{html.escape(text)}</pre>'


def cards(group):
    n = len(group) if len(group) in (1, 2, 3) else 2
    return f'<div class="cols c{n}">' + "".join(f'<div class="card"><h5>{html.escape(a)}</h5><p>{md(b)}</p></div>' for a, b in group) + "</div>"


def part_html(part, number, made, sources, guide, cwd):
    o = [f'<section><h2 data-n="{number:02d}">{md(part["title"])}</h2>']
    blocks, n, last, first_sec, cited = part["blocks"], 0, None, True, []

    def close_cites():
        if cited:
            nums = sorted({sources[k][0] for k in cited if k in sources})
            if nums:
                o.append(f'<p class="fine cite">Sources: {", ".join(str(x) for x in nums)}</p>')
            cited.clear()

    while n < len(blocks):
        b = blocks[n]; kind = b[0]
        if kind == "p":
            o.append(f"<p>{md(b[1])}</p>")
        elif kind == "lede":
            o.append(f'<p class="lede">{md(b[1])}</p>')
        elif kind == "sec":
            close_cites()
            plain = first_sec and not any(x[0] in ("p", "lede") for x in blocks[:n])
            klass = "" if plain else ' class="deep"'
            o.append(f"<h3{klass}>{md(b[1])}</h3>"); first_sec = False
        elif kind == "sub":
            o.append(f"<h4>{md(b[1])}</h4>")
        elif kind == "list":
            o.append("<ul>" + "".join(f"<li>{md(t)}</li>" for t in b[1]) + "</ul>")
        elif kind == "steps":
            o.append("<table>" + "".join(f'<tr><td class="n">{k + 1}</td><td class="r"><p>{md(t)}</p></td></tr>' for k, t in enumerate(b[1])) + "</table>")
        elif kind == "prog":
            last = made[b[1]]
            o.append(listing_html(last))
            if last["ran"] and last["out"]:
                o.append(said(last["out"], "What it printed"))
        elif kind == "said":
            o.append(said(b[2], b[1]))
        elif kind == "run":
            o.append(f'<div class="fname">$ {html.escape(b[1])}</div>' + said(run_command(b[1], cwd), "What it printed"))
        elif kind == "table":
            o.append('<table class="grid">' + "".join("<tr>" + "".join(f"<td>{md(c)}</td>" for c in r) + "</tr>" for r in b[1]) + "</table>")
        elif kind == "fig":
            o.append(f'<div class="fig">{b[1]}</div>')
        elif kind == "note":
            rows = []
            while n < len(blocks) and blocks[n][0] == "note":
                _, tags, text = blocks[n]
                if last is None:
                    problems.append(f"part '{part['title']}': a @note comes before any listing.")
                else:
                    idx = sorted(i for t in tags.split("+") for i in last["tags"].get(t, []))
                    missing = [t for t in tags.split("+") if t not in last["tags"]]
                    if missing:
                        problems.append(f"@note {tags}: listing '{last['file']}' has no line marked @@{missing[0]}.")
                    else:
                        code = "\n".join(hl_lines(dedent([last["lines"][i] for i in idx]), last["lang"], "plain" in last["opts"]))
                        rows.append(f'<tr><td class="l"><div class="ref">{line_ref(idx)}</div><pre class="gh">{code}</pre></td><td class="r"><p>{md(text)}</p></td></tr>')
                n += 1
            o.append("<table>" + "".join(rows) + "</table>")
            continue
        elif kind == "card":
            group = []
            while n < len(blocks) and blocks[n][0] == "card":
                group.append((blocks[n][1], blocks[n][2])); n += 1
            o.append(cards(group))
            continue
        elif kind == "watch":
            o.append("<h5>Watch for</h5><ul>" + "".join(f"<li>{md(t)}</li>" for t in b[1]) + "</ul>")
        elif kind == "fine":
            o.append(f'<p class="fine">{md(b[1])}</p>')
        elif kind == "sources":
            cited.extend(k for k in b[1] if k != "own")
        n += 1
    close_cites()
    o.append("</section>")
    return "".join(o)


def front_html(head, parts):
    logo = re.sub(r'width="[\d.]+" height="[\d.]+"', "", (ASSETS / "logo.svg").read_text(), count=1)
    title, tail = one(head, "title"), one(head, "tail")
    stats = "".join(f"<div><b>{html.escape(a.strip())}</b><span>{html.escape(b.strip())}</span></div>" for a, b in (s.split("|", 1) for s in head.get("stat", [])))
    o = [f'<section class="cover"><div class="logo">{logo}</div><h1>{html.escape(title)}<span>{html.escape(tail)}</span></h1><p class="lede">{md(one(head, "lede"))}</p>']
    if stats:
        o.append(f'<div class="stats">{stats}</div>')
    o.append('</section><section><h2 data-n="00">What this is</h2>')
    if one(head, "what"):
        o.append(f'<p class="lede">{md(one(head, "what"))}</p>')
    for extra in head.get("about", []):
        o.append(f"<p>{md(extra)}</p>")
    if head.get("how"):
        o.append("<h3>How each part goes</h3><table>" + "".join(f'<tr><td class="n">{k + 1}</td><td class="r"><p>{md(t)}</p></td></tr>' for k, t in enumerate(head["how"])) + "</table>")
    for fine in head.get("fine", []):
        o.append(f'<p class="fine">{md(fine)}</p>')
    o.append('<h3>The parts</h3><div class="toc">' + "".join(f"<div><span>{k + 1:02d}</span>{md(p['title'])}</div>" for k, p in enumerate(parts)) + "</div></section>")
    return "".join(o)


def sources_html(head, sources):
    rows = "".join(f'<tr><td class="n">{n}</td><td class="r"><p>{html.escape(t)}<br><a class="mono fine" href="{html.escape(u)}">{html.escape(u)}</a></p></td></tr>' for n, t, u in sorted(sources.values()))
    closing = "".join(f'<p class="fine">{md(t)}</p>' for t in head.get("checked", []))
    return f'<section><h2 data-n="→">Sources</h2><table>{rows}</table>{closing}</section>'


# ---------------------------------------------------------------- checks that need no compiler
def check_text(head, parts, sources):
    allowed = set(" ".join(head.get("acronyms", [])).split())
    emoji = re.compile("[\U0001F000-\U0001FAFF☀-☄☆-➿️]")
    used, own, caps = set(), 0, set()

    def title_check(t, where):
        if t.rstrip().endswith("."):
            problems.append(f"{where}: a title does not end in a full stop: '{t}'")

    def prose_check(t, where):
        if emoji.search(t):
            problems.append(f"{where}: no emojis.")
        if re.search(r"(?<!× )PARADOX(?!ICA)", t):
            problems.append(f"{where}: the company is written '★★★★★ × PARADOX' or 'PARADOXICA Ltd.', never 'PARADOX' alone.")
        bare = re.sub(r"`[^`]*`", "", t)
        for w in re.findall(r"\b[A-Z]{2,6}\b", bare):
            if w not in allowed:
                caps.add(w)
        if len(bare.split()) > 110:
            warnings.append(f"{where}: a paragraph of {len(bare.split())} words. Keep paragraphs short: '{bare[:60]}...'")

    title_check(one(head, "title"), "title")
    for key in ("lede", "what"):
        prose_check(one(head, key), key)
    for part in parts:
        where = f"part '{part['title']}'"
        title_check(part["title"], where); prose_check(part["title"], where)
        open_sec, declared, has_text, figures = f"{where}, opening", None, False, []

        def close():
            nonlocal own
            if not has_text:
                return
            if declared is None:
                problems.append(f"{open_sec}: no @sources line. Every section says which sources back it, or '@sources own' when it states only the reader's own facts and reasoning.")
            elif declared == ["own"]:
                own += 1
                for f in figures[:3]:
                    warnings.append(f"{open_sec}: a figure in a section marked '@sources own'. Is it the reader's own figure? '{f}'")

        for b in part["blocks"]:
            if b[0] == "sec":
                close()
                open_sec, declared, has_text, figures = f"{where}, section '{b[1]}'", None, False, []
                title_check(b[1], open_sec); prose_check(b[1], open_sec)
            elif b[0] == "sources":
                declared = b[1]
                if not declared:
                    problems.append(f"{open_sec}: @sources needs keys from sources.tsv, or 'own'.")
                for k in declared:
                    if k != "own" and k not in sources:
                        problems.append(f"{open_sec}: source '{k}' is not in sources.tsv.")
                    used.add(k)
            elif b[0] in ("p", "lede", "fine"):
                has_text = True; prose_check(b[1], open_sec)
                if not b[1].strip():
                    problems.append(f"{open_sec}: an @{b[0]} with no text.")
                figures += re.findall(r"[^.]*\b\d[\d,.]*\b[^.]*", re.sub(r"`[^`]*`", "", b[1]))[:1]
            elif b[0] in ("list", "steps", "watch"):
                has_text = True
                for t in b[1]:
                    prose_check(t, open_sec)
            elif b[0] in ("note", "card"):
                has_text = True; prose_check(b[2], open_sec)
                if not b[2].strip():
                    problems.append(f"{open_sec}: '@{b[0]} {b[1]}' has no text. Its text goes on the lines straight after it.")
                if b[0] == "card":
                    title_check(b[1], open_sec)
            elif b[0] == "table":
                has_text = True
                for r in b[1]:
                    for c in r:
                        prose_check(c, open_sec)
            elif b[0] == "sub":
                title_check(b[1], open_sec)
            elif b[0] == "prog":
                _, name, lang, opts, code = b
                mark = "//" if lang in SLASH_COMMENT else "#" if lang in HASH_COMMENT else None
                if mark:
                    for l in code.split("\n"):
                        m = re.search(re.escape(mark) + r"\s+([a-z]\S*)", TAG.sub("", l))
                        # A comment may open with a name from the code, such as std::cout, exactly as the code spells it.
                        if m and not l.lstrip().startswith("#!") and not re.search(r"::|_|\(|\.", m.group(1)):
                            warnings.append(f"listing '{name}': a comment that starts in lower case. Comments are capitalised: '{l.strip()[:60]}'"); break
                if lang == "cpp" and re.search(r"\busing\s+namespace\b", code):
                    problems.append(f"listing '{name}': never 'using namespace'. Write std:: on every library name.")
        close()
        # A listing that was not run must say, straight after, how it was checked.
        bl = part["blocks"]
        for k, b in enumerate(bl):
            if b[0] == "prog" and ("norun" in b[3] or "fragment" in b[3]) and "isfile" not in b[3]:
                if k + 1 >= len(bl) or bl[k + 1][0] != "fine":
                    problems.append(f"listing '{b[1]}' is not run, so the next line must be @fine saying how it was checked.")
    for k in sources:
        if k not in used:
            warnings.append(f"sources.tsv: '{k}' is never cited. Remove it or cite it.")
    if caps:
        warnings.append("capitals that may be unexplained abbreviations (write them out, or list them on an 'acronyms:' line if the reader uses them himself): " + ", ".join(sorted(caps)))
    return own


# ---------------------------------------------------------------- HTML to PDF
def find_chrome():
    import os
    for c in (os.environ.get("CHROME"), shutil.which("google-chrome"), shutil.which("chromium"), shutil.which("chromium-browser"),
              "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"):
        if c and pathlib.Path(c).exists():
            return c
    return None


def render(html_path, pdf_path, title, footer):
    try:
        from playwright.sync_api import sync_playwright
        from pypdf import PdfReader, PdfWriter
        from reportlab.pdfgen import canvas
        from reportlab.lib.pagesizes import A4
        from reportlab.lib.colors import HexColor
    except ImportError as e:
        stop(f"Missing a Python package ({e.name}). Install with: pip install playwright pypdf reportlab pygments")
    foot = ('<div style="width:100%;font-family:\'DM Sans\',\'DejaVu Sans\',sans-serif;font-size:6.4pt;color:#6a6a6a;padding:0 13mm;display:flex;justify-content:space-between">'
            f'<span>{html.escape(footer)}</span><span><span class="pageNumber"></span> / <span class="totalPages"></span></span></div>')
    chrome = find_chrome()
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path=chrome, args=["--no-sandbox"]) if chrome else p.chromium.launch()
        pg = b.new_page()
        pg.goto(f"file://{html_path}")
        pg.wait_for_timeout(900)
        pg.pdf(path=str(pdf_path), format="A4", print_background=True, display_header_footer=True, header_template="<span></span>", footer_template=foot, prefer_css_page_size=True)
        b.close()
    # Chrome leaves the page margin white. A black page goes under every page.
    under = html_path.parent / "black.pdf"
    c = canvas.Canvas(str(under), pagesize=A4); c.setFillColor(HexColor("#000000")); c.rect(0, 0, A4[0], A4[1], stroke=0, fill=1); c.save()
    r = PdfReader(str(pdf_path)); w = PdfWriter()
    for page in r.pages:
        bg = PdfReader(str(under)).pages[0]; bg.merge_page(page); w.add_page(bg)
    w.add_metadata({"/Title": title, "/Author": "PARADOXICA Ltd."})
    w.write(str(pdf_path))
    if shutil.which("qpdf"):
        small = str(pdf_path) + ".small"
        if subprocess.run(["qpdf", "--object-streams=generate", "--recompress-flate", "--compression-level=9", str(pdf_path), small]).returncode in (0, 3):
            shutil.move(small, str(pdf_path))
    return len(r.pages)


def thin_pages(pdf_path):
    """Pages after the cover that hold three lines of text or fewer: usually something stranded by a page break."""
    from pypdf import PdfReader
    thin = []
    for n, page in enumerate(PdfReader(str(pdf_path)).pages, start=1):
        lines = [l for l in (page.extract_text() or "").split("\n") if l.strip()]
        if n > 1 and len(lines) <= 3:
            thin.append(n)
    return thin


def main():
    args = [a for a in sys.argv[1:] if a != "check"]
    if len(args) != 1:
        stop("Usage: python3 build.py <guide-folder> [check]")
    guide = pathlib.Path(args[0]).resolve()
    if not (guide / "guide.txt").exists():
        stop(f"No guide.txt in {guide}. Start from the skill's example folder.")
    head, parts = parse((guide / "guide.txt").read_text())
    for key in ("title", "lede", "file"):
        if not one(head, key):
            stop(f"guide.txt: the top of the file needs a '{key}:' line.")
    sources = {}
    tsv = guide / "sources.tsv"
    if tsv.exists():
        for l in tsv.read_text().split("\n"):
            f = l.split("\t")
            if len(f) == 3 and f[0].strip():
                sources[f[0].strip()] = (len(sources) + 1, f[1].strip(), f[2].strip())
            elif l.strip():
                problems.append(f"sources.tsv: each line is key, title, address, separated by tabs: '{l[:50]}'")
    made = make_listings(guide, parts)
    own = check_text(head, parts, sources)
    cwd = (guide / one(head, "cwd", ".")).resolve()
    title = one(head, "title") + one(head, "tail")
    body = "".join(part_html(p, k + 1, made, sources, guide, cwd) for k, p in enumerate(parts))
    for w in warnings:
        print("CHECK THIS  ", w)
    for p in problems:
        print("PROBLEM     ", p)
    ran = sum(1 for e in made.values() if e["ran"])
    print(f"{len(parts)} parts, {len(made)} listings ({ran} compiled or run), {len(sources)} sources, {own} sections marked own, {len(problems)} problems, {len(warnings)} to check")
    if problems:
        stop("Not built. Fix every PROBLEM line, then run again.")
    if "check" in sys.argv:
        return
    doc = f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>{html.escape(title)}</title><style>{css()}</style></head><body>{front_html(head, parts)}{body}{sources_html(head, sources) if sources else ""}</body></html>'
    out = guide / "out"; out.mkdir(exist_ok=True)
    page = out / f"{one(head, 'file')}.html"
    page.write_text(doc)
    pdf = guide / f"{one(head, 'file')}.pdf"
    pages = render(page, pdf, title, one(head, "footer", title))
    thin = thin_pages(pdf)
    if thin:
        print("CHECK THIS   nearly empty pages (move or trim text so nothing is stranded): " + ", ".join(str(n) for n in thin))
    print(f"{pdf}  {pages} pages. Now look at every page before sending it.")


if __name__ == "__main__":
    main()
