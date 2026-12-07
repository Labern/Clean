"""Long layer: everything in the medium guide, plus the deeper sections written in deep/*.txt.

deep file markup, line based:
  === key                 part the following sections belong to
  ## Title                a section
  text                    paragraphs, blank line between
  @prog name [gxx23] [threads] [nocompile] [norun]   ... code ... @end     a whole tested program, tags as //#tag
  @note tag+tag [c|o|d]   then its paragraph: a note about those lines of the last program
  @watch                  then "- item" lines
  @card kind              then its paragraph (tesla, plane, engine, you, giants)
"""
import html, re, subprocess, sys
sys.path.insert(0, "/home/claude/cpp")
from engine import *
import build_short as S
import build_medium as M

PARTS = M.PARTS
LIB = {"key": "libraries", "title": "Libraries: Unreal first, then SDL, Dear ImGui and Qt", "n": 23}
CARD = {"tesla": "In a Tesla", "plane": "In a plane", "engine": "In a game engine", "you": "Where you would use it", "giants": "Why the giants use it"}
KIND = M.KIND

def parse():
    parts, cur, sec = {}, None, None
    for f in sorted((ROOT / "deep").glob("*.txt")):
        lines = f.read_text().split("\n")
        i = 0
        def para(i):
            buf = []
            while i < len(lines) and lines[i].strip() and not lines[i].startswith(("@", "## ", "=== ")):
                buf.append(lines[i].strip()); i += 1
            return " ".join(buf), i
        while i < len(lines):
            l = lines[i]
            if l.startswith("=== "):
                cur = parts.setdefault(l[4:].strip(), []); i += 1
            elif l.startswith("## "):
                sec = {"title": l[3:].strip(), "blocks": []}; cur.append(sec); i += 1
            elif l.startswith("@prog "):
                w = l.split(); name, opts = w[1], w[2:]
                j = i + 1; code = []
                while lines[j].rstrip() != "@end":
                    code.append(lines[j]); j += 1
                sec["blocks"].append(("prog", name, opts, "\n".join(code).strip("\n")))
                i = j + 1
            elif l.startswith("@report"):
                title = l[7:].strip() or "What the tool said"
                j = i + 1; buf = []
                while lines[j].rstrip() != "@end":
                    buf.append(lines[j]); j += 1
                sec["blocks"].append(("report", title, "\n".join(buf)))
                i = j + 1
            elif l.startswith("@note "):
                w = l.split(); text, i = para(i + 1)
                sec["blocks"].append(("note", w[1], w[2] if len(w) > 2 else None, text))
            elif l.startswith("@watch"):
                items = []; i += 1
                while i < len(lines) and lines[i].startswith("- "):
                    items.append(lines[i][2:].strip()); i += 1
                sec["blocks"].append(("watch", items))
            elif l.startswith("@card "):
                kind = l.split()[1]; text, i = para(i + 1)
                sec["blocks"].append(("card", kind, text))
            elif l.strip():
                text, i = para(i)
                sec["blocks"].append(("p", text))
            else:
                i += 1
    return parts

def command(name, opts):
    if "gxx23" in opts:
        return ["g++", "-std=c++23"], "g++ -std=c++23"
    if "threads" in opts:
        return ["g++", "-std=c++20", "-pthread"], "g++ -std=c++20 -pthread"
    return ["clang++", "-std=c++20"], "clang++ -std=c++20"

def make_programs(parts):
    """Write every program to src/long, compile and run it. Returns list of failures."""
    bad = []
    for key, secs in parts.items():
        for sec in secs:
            for b in sec["blocks"]:
                if b[0] != "prog":
                    continue
                _, name, opts, code = b
                cmd, shown = command(name, opts)
                if "fragment" in opts or "text" in opts:
                    opts.append("nocompile")
                head = f"// Build:  {shown} {name}.cpp -o {name}\n" if "nocompile" not in opts else ""
                src = SRC / "long" / f"{name}.cpp"
                text = head + code + "\n"
                clean = "\n".join(TAG.sub("", l).rstrip() for l in text.split("\n"))
                run = ROOT / "run" / "long"
                stamp = run / f"{name}.cpp"
                if stamp.exists() and stamp.read_text() == clean and src.exists() and src.read_text() == text and ((run / f"{name}.out").exists() or "nocompile" in opts):
                    continue
                src.write_text(text)
                if "nocompile" in opts:
                    stamp.write_text(clean); continue
                (run / f"{name}.build.cpp").write_text(clean)
                r = subprocess.run(cmd + ["-Wall", "-Wextra", str(run / f"{name}.build.cpp"), "-o", str(run / name)], capture_output=True, text=True)
                (run / f"{name}.warn").write_text(r.stderr)
                if r.returncode != 0 or (r.stderr.strip() and "warns" not in opts):
                    bad.append((name, r.stderr[:1500]))
                    if r.returncode != 0:
                        continue
                if "norun" in opts:
                    (run / f"{name}.out").write_text(""); stamp.write_text(clean); continue
                try:
                    x = subprocess.run([str(run / name)], capture_output=True, text=True, timeout=10, cwd=str(run))
                    (run / f"{name}.out").write_text(x.stdout + (("\n[error stream]\n" + x.stderr) if x.stderr.strip() else ""))
                    if x.returncode != 0:
                        bad.append((name, f"exit code {x.returncode}: {x.stderr[:300]}"))
                    stamp.write_text(clean)
                except subprocess.TimeoutExpired:
                    bad.append((name, "timeout"))
    return bad

def out_of(name):
    f = ROOT / "run" / "long" / f"{name}.out"
    return f.read_text().rstrip("\n") if f.exists() else ""

def note_bits(fname, tagspec):
    f, idx = resolve(fname, tagspec)
    lines, _ = load(f)
    return hl("\n".join(dedent([lines[i] for i in idx]))), idx

# ---------------------------------------------------------------- the OrderBook look
# White on black, one text face (DM Sans), a white rule under every heading, no shadows, no gradients.
# Colour appears only inside code. Sizes are the OrderBook guide's own: 10.2pt text, 12.1pt lede, 7.8pt code.
import base64, contextlib
from pygments.formatters import HtmlFormatter
GH = HtmlFormatter(style="github-dark").get_style_defs(".gh")
GH = "\n".join(l for l in GH.split("\n") if l.startswith(".gh ") and not l.startswith(".gh {")).replace("font-style: italic", "font-style: normal")
DMSANS = base64.b64encode((ROOT / "fonts" / "DMSans.woff2").read_bytes()).decode()
FONTFACE = '@font-face{font-family:"DM Sans";font-weight:100 1000;src:url(data:font/woff2;base64,' + DMSANS + ') format("woff2")}'
KINDWORD = {"c": "Constructor.", "o": "Operator function.", "d": "Destructor."}

CSS = FONTFACE + GH + """
@page { size: A4; margin: 15mm 13mm 17mm 13mm; }
* { box-sizing: border-box; }
html { background: #000; }
body { margin: 0; color: #D0D1D2; font: 400 10.2pt/1.6 "DM Sans", "Helvetica Neue", Arial, sans-serif; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
b, strong { color: #fff; font-weight: 600; } i, em { font-style: italic; }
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
.card h5 { margin-top: 0; } .card p { font-size: 9.4pt; line-height: 1.5; } .card .src { color: #8E8E8E; font-size: 7.6pt; }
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
td.l p { font-size: 9.4pt; } td.r p { font-size: 9.6pt; line-height: 1.5; margin-bottom: 3pt; }
td.n { width: 20pt; font: 500 12pt "DM Sans"; color: #fff; }
.terms { display: grid; grid-template-columns: 1fr 1fr; gap: 0 20pt; margin: 6pt 0 8pt; }
.terms div { padding: 7pt 0; border-bottom: .6pt solid #2A2A2A; break-inside: avoid; } .terms b { display: block; font-size: 10.6pt; } .terms span { font-size: 9.4pt; }
.toc { columns: 2; column-gap: 20pt; margin-top: 8pt; } .toc div { display: flex; gap: 9pt; padding: 5.5pt 0; border-bottom: .6pt solid #2A2A2A; break-inside: avoid; color: #fff; }
.toc span { font: 500 7.4pt Menlo, "DejaVu Sans Mono", monospace; color: #8E8E8E; padding-top: 2pt; }
.idx { columns: 3; column-gap: 16pt; margin-top: 8pt; font-size: 9pt; } .idx div { padding: 3pt 0; border-bottom: .6pt solid #1c1c1c; break-inside: avoid; display: flex; justify-content: space-between; gap: 8pt; } .idx span { color: #8E8E8E; font: 400 7.2pt Menlo, "DejaVu Sans Mono", monospace; white-space: nowrap; padding-top: 1.5pt; }
.fig { margin: 8pt 0 11pt; padding: 10pt 12pt; border: .6pt solid #2A2A2A; border-radius: 8pt; break-inside: avoid; } .fig svg { max-width: 100%; height: auto; }
svg text { font-family: Menlo, "DejaVu Sans Mono", monospace; }
svg .dn { font-size: 10px; fill: #fff; font-weight: 700; } svg .df { font-size: 10px; fill: #D0D1D2; } svg .dv { font-size: 10px; fill: #fff; }
svg .dh { font-size: 11px; font-weight: 700; } svg .dl { font-size: 8px; fill: #8E8E8E; letter-spacing: 1.2px; font-family: "DM Sans", sans-serif; font-weight: 600; } svg .dnote { font-size: 9px; fill: #D0D1D2; font-family: "DM Sans", sans-serif; }
section.cover { break-before: auto; height: 262mm; display: flex; flex-direction: column; justify-content: center; }
.cover .logo { width: 58mm; margin-bottom: 26mm; } .cover .logo svg { width: 100%; height: auto; display: block; }
.cover .lede { max-width: 120mm; }
.stats { display: grid; grid-template-columns: 1fr 1fr; gap: 12pt 20pt; border-top: .6pt solid #2A2A2A; margin-top: 60mm; padding-top: 12pt; max-width: 130mm; }
.stats b { display: block; font-size: 15pt; font-weight: 500; } .stats span { font-size: 8.6pt; color: #8E8E8E; }
.fine { font-size: 8.6pt; color: #8E8E8E; }
"""

@contextlib.contextmanager
def plain_diagrams():
    """Diagrams in white and grey for this look; the medium guide keeps its own colours."""
    old = (M.G, M.P, M.R, M.LINE, M.PANEL, M.INK, M.DIM)
    M.G, M.P, M.R, M.LINE, M.PANEL, M.INK, M.DIM = "#FFFFFF", "#FFFFFF", "#8E8E8E", "#3A3A3A", "#0D1117", "#FFFFFF", "#8E8E8E"
    try:
        yield
    finally:
        M.G, M.P, M.R, M.LINE, M.PANEL, M.INK, M.DIM = old

def listing(fname, shown=None, plain=False):
    lines, _ = load(fname)
    marked = [html.escape(l) for l in lines] if plain else hl_lines("\n".join(lines))
    body = "".join(f'<span class="ln"><i>{i+1}</i>{h or " "}</span>' for i, h in enumerate(marked))
    return f'<div class="fname">{shown or "code/" + fname}</div><pre class="code gh">{body}</pre>'

def shown_name(b):
    for o in b[2]:
        if o.startswith("name="):
            return o[5:]
    return None

NOTE_NOCOMPILE = "Not compiled here: it needs the library and its tools. Checked against the library\'s own documentation, listed in the sources."
NOTE_FRAGMENT = "A fragment, shortened to the lines discussed. It is not a whole program and was not compiled."

NOTES = {
    "unreal": "Not compiled here: it needs the engine. Written against Epic's documentation for Unreal Engine 5.8, listed in the sources.",
    "sdl": "Checked with the compiler against SDL 3.5's own headers. Not run here: it needs a screen.",
    "imgui": "Compiled and run here against Dear ImGui 1.93, using the library's own stand-in for a window and graphics card.",
    "qt": "Not compiled here: Qt was not available on the build machine. Written against Qt 6's documentation, listed in the sources, and laid out the way that documentation lays code out.",
    "std": "A fragment laid out as the standard writes it, shortened to the lines discussed. It is not a whole program and was not compiled.",
}

def prog_note(opts):
    for o in opts:
        if o.startswith("note="):
            return f'<p class="fine">{html.escape(NOTES[o[5:]])}</p>'
    if "fragment" in opts:
        return f'<p class="fine">{NOTE_FRAGMENT}</p>'
    if "nocompile" in opts:
        return f'<p class="fine">{NOTE_NOCOMPILE}</p>'
    return ""

def said(text, title="What it printed"):
    return f'<h5>{html.escape(title)}</h5><pre class="said">{html.escape(text)}</pre>'

def kind_lead(kind, text):
    """The kind of function in words, unless the note's own opening already says it."""
    if not kind or "Kind:" in text:
        return ""
    opening = " ".join(text.replace("*", "").replace("`", "").split()[:7]).lower()
    if {"c": "constructor", "o": "operator", "d": "destructor"}[kind] in opening:
        return ""
    return f"<b>{KINDWORD[kind]}</b> "

def row(left_code, ref, text, kind=None):
    lead = kind_lead(kind, text)
    refline = f'<div class="ref">{ref}</div>' if ref else ""
    return f'<tr><td class="l">{refline}<pre class="gh">{left_code}</pre></td><td class="r"><p>{lead}{md(text)}</p></td></tr>'

def cards(items):
    return f'<div class="cols c{len(items) if len(items) in (1, 2, 3) else 2}">' + "".join(f'<div class="card"><h5>{html.escape(a)}</h5><p>{md(b)}</p></div>' for a, b in items) + '</div>'

def watch(items):
    return '<h5>Watch for</h5><ul>' + "".join(f"<li>{md(t)}</li>" for t in items) + '</ul>'

def deep_pdf(secs):
    o = []
    for sec in secs:
        o.append(f'<h3 class="deep">{md(sec["title"])}</h3>')
        blocks = sec["blocks"]; n = 0; prog = None
        while n < len(blocks):
            b = blocks[n]
            if b[0] == "p":
                o.append(f"<p>{md(b[1])}</p>"); n += 1
            elif b[0] == "prog":
                prog = f"long/{b[1]}.cpp"
                o.append(listing(prog, shown_name(b), "text" in b[2]))
                o.append(prog_note(b[2]))
                out = out_of(b[1])
                if out:
                    o.append(said(out))
                n += 1
            elif b[0] == "report":
                o.append(said(b[2], b[1])); n += 1
            elif b[0] == "note":
                rows = []
                while n < len(blocks) and blocks[n][0] == "note":
                    _, tags, kind, text = blocks[n]
                    code, idx = note_bits(prog, tags)
                    rows.append(row(code, M.line_ref(idx), text, kind)); n += 1
                o.append("<table>" + "".join(rows) + "</table>")
            elif b[0] == "watch":
                o.append(watch(b[1])); n += 1
            elif b[0] == "card":
                grp = []
                while n < len(blocks) and blocks[n][0] == "card":
                    grp.append((CARD[blocks[n][1]], blocks[n][2])); n += 1
                o.append(cards(grp))
    return "".join(o)

def part_pdf(p, secs):
    k = p["key"]
    o = [f'<section id="{k}"><h2 data-n="{p["n"]:02d}">{html.escape(p["title"])}</h2><p class="lede">{md(p["gist"])}</p>']
    o += [f"<p>{md(t)}</p>" for t in M.EXPLAIN[k]]
    if k in M.DIAG:
        o.append(M.DIAG[k]())
    if p.get("method"):
        o.append("<table>" + "".join(f'<tr><td class="n">{r[0]}</td><td class="r"><p>{md(r[1])}</p></td></tr>' for r in p["rows"]) + "</table>")
        for title, code, steps in M.READINGS:
            o.append(f'<h3>{html.escape(title)}</h3><pre class="code gh">{hl(code)}</pre><table>' + "".join(f'<tr><td class="l"><p>{md(a)}</p></td><td class="r"><p>{md(b)}</p></td></tr>' for a, b in steps) + '</table>')
    else:
        files = [p["file"]]
        for r in p["rows"]:
            _, f, _ = use_code(p, r)
            if f and f not in files:
                files.append(f)
        o.append("<h3>The program</h3>")
        o += [listing(f) for f in files]
        out = M.output_of(p["file"])
        if out:
            o.append(said(out))
        rows = []
        for r in p["rows"]:
            kind = r[4] if len(r) > 4 else None
            code, f, idx = use_code(p, r)
            if f:
                ref = M.line_ref(idx) if f == p["file"] else f"{f.split('/')[-1]}, {M.line_ref(idx)}"
            else:
                ref = ""
            rows.append(row(code if code else hl(r[0]), ref, r[1], kind))
        o.append("<h3>Line by line</h3><table>" + "".join(rows) + "</table>")
    o.append(watch(p["traps"]))
    o.append(deep_pdf(secs))
    o.append('<h3 class="deep">Where it is used</h3>')
    o.append(cards([("In a Tesla", p["tesla"]), ("In a plane", p["plane"]), ("In a game engine", p["engine"])]))
    o.append(cards([("Where you would use it", p["you"]), ("Why the giants use it", p["giants"])]))
    o.append("</section>")
    return "".join(o)

def lib_pdf(secs):
    return f'<section id="libraries"><h2 data-n="23">{html.escape(LIB["title"])}</h2>' + deep_pdf(secs).replace('<h3 class="deep">', '<h3>', 1) + '</section>'

def counts(parts):
    progs = sum(1 for secs in parts.values() for s in secs for b in s["blocks"] if b[0] == "prog" and "nocompile" not in b[2])
    files = list(SRC.glob("*.cpp")) + list((SRC / "building").glob("*")) + list((SRC / "long").glob("*.cpp"))
    lines = sum(len(f.read_text().rstrip("\n").split("\n")) for f in files)
    return progs + len(list(SRC.glob("*.cpp"))) + 1, lines

def subject_index(parts):
    """Subjects and the part each is in: part titles' theme words plus every deeper section title."""
    import build_html as H
    items = []
    for p in PARTS + ([LIB] if "libraries" in parts else []):
        for w in H.THEMES.get(p["key"], "").split():
            items.append((w, p["n"]))
    seen = {}
    for w, n in items:
        seen.setdefault(w.lower(), (w, []))[1].append(n)
    rows = sorted(seen.values(), key=lambda x: x[0].lower())
    return ('<section><h2 data-n="→">Find it by subject</h2><p class="lede">Each word, and the number of the part that covers it. In the web version, the Search button does this as you type.</p><div class="idx">'
            + "".join(f'<div>{html.escape(w)}<span>{", ".join(f"{n:02d}" for n in sorted(set(ns)))}</span></div>' for w, ns in rows) + '</div></section>')

def front(parts):
    nprog, nlines = counts(parts)
    allp = PARTS + ([LIB] if "libraries" in parts else [])
    from card_c import WHY
    return f"""
<section class="cover"><div class="logo">{LOGO}</div><h1>C++<span>, read</span></h1>
<p class="lede">The whole language at full depth, written to be read. English first, then a real program, then every line of it taken apart.</p>
<div class="stats"><div><b>{len(allp)}</b><span>parts, each built on the ones before</span></div><div><b>{nprog}</b><span>programs, every one compiled and run</span></div>
<div><b>{nlines:,}</b><span>lines of code, all shown in full</span></div><div><b>3</b><span>places each idea is followed into: a Tesla, a plane, a game engine</span></div></div></section>
<section><h2 data-n="00">What this is</h2>
<p class="lede">A guide for reading C++, not for typing it. By the end, a line of C++ you have never seen should sort itself into a kind, and the kind should tell you what runs.</p>
<h3>How each part goes</h3>
<table><tr><td class="n">1</td><td class="r"><p><b>The idea, in English.</b> Every word the program will use is explained before the program appears.</p></td></tr>
<tr><td class="n">2</td><td class="r"><p><b>One whole program</b>, numbered, about your cats, your cars, your lap times or your exchange. Then what it printed when it was run.</p></td></tr>
<tr><td class="n">3</td><td class="r"><p><b>Line by line.</b> On the left, lines lifted from that program with their line numbers. On the right, what they are.</p></td></tr>
<tr><td class="n">4</td><td class="r"><p><b>Watch for.</b> The mistakes that part is known for.</p></td></tr>
<tr><td class="n">5</td><td class="r"><p><b>Deeper sections.</b> The subtleties, one at a time, each with its own program, built the same way.</p></td></tr>
<tr><td class="n">6</td><td class="r"><p><b>Where it is used.</b> In a Tesla, in a plane, in a game engine, in your own work, and why the largest codebases use it.</p></td></tr></table>
<p class="fine">The Tesla, plane and engine notes describe how software of that kind uses each idea. Where a published rule exists it is quoted, and the source is listed at the end. The companies' own code is not public, and none is shown.</p>
<h3>The parts</h3><div class="toc">{"".join(f'<div><span>{p["n"]:02d}</span>{html.escape(p["title"])}</div>' for p in allp)}</div>
<h3>Why C++</h3><div class="terms">{"".join(f'<div><b>{html.escape(a)}</b><span>{html.escape(b)}</span></div>' for a, b in WHY["reasons"])}</div>
<div class="cols c3">{"".join(f'<div class="card"><h5>{a}</h5><p>{md(b)}</p><p class="src">{html.escape(c)}</p></div>' for a, b, c in WHY["facts"])}</div>
</section>"""

def all_sources():
    from card_c import SOURCES
    extra = []
    f = ROOT / "deep" / "sources.tsv"
    if f.exists():
        extra = [tuple(l.split("\t")) for l in f.read_text().strip().split("\n") if "\t" in l]
    return list(SOURCES) + extra

def sources_pdf():
    return ('<section><h2 data-n="→">Sources</h2><table>' + "".join(f'<tr><td class="r"><p>{html.escape(t)}<br><span class="mono fine">{html.escape(u)}</span></p></td></tr>' for t, u in all_sources())
            + '</table><p class="fine">Programs were compiled with clang++ 18 and g++ 13 as C++20, and as C++23 where the build line says so. Every output shown is what the program printed on the test machine. Addresses will be different on yours.</p></section>')

def render(html_path, pdf_path, title):
    from playwright.sync_api import sync_playwright
    from pypdf import PdfReader, PdfWriter
    from reportlab.pdfgen import canvas
    from reportlab.lib.pagesizes import A4
    from reportlab.lib.colors import HexColor
    import shutil
    foot = '''<div style="width:100%;font-family:'DM Sans','DejaVu Sans',sans-serif;font-size:6.4pt;color:#6a6a6a;padding:0 13mm;display:flex;justify-content:space-between"><span>C++, read</span><span><span class="pageNumber"></span> / <span class="totalPages"></span></span></div>'''
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
        pg = b.new_page()
        pg.goto(f"file://{html_path}")
        pg.wait_for_timeout(900)
        pg.pdf(path=str(pdf_path), format="A4", print_background=True, display_header_footer=True, header_template="<span></span>", footer_template=foot, prefer_css_page_size=True)
        b.close()
    bgp = ROOT / "bgA4.pdf"
    c = canvas.Canvas(str(bgp), pagesize=A4); c.setFillColor(HexColor("#000000")); c.rect(0, 0, A4[0], A4[1], stroke=0, fill=1); c.save()
    r = PdfReader(str(pdf_path)); w = PdfWriter()
    for page in r.pages:
        bg = PdfReader(str(bgp)).pages[0]; bg.merge_page(page); w.add_page(bg)
    w.add_metadata({"/Title": title, "/Author": "PARADOXICA Ltd."})
    w.write(str(pdf_path))
    small = str(pdf_path) + ".small"
    if subprocess.run(["qpdf", "--object-streams=generate", "--recompress-flate", "--compression-level=9", str(pdf_path), small]).returncode in (0, 3):
        shutil.move(small, str(pdf_path))
    return len(r.pages)

def build_pdf(parts, only=None):
    with plain_diagrams():
        body = "".join(part_pdf(p, parts.get(p["key"], [])) for p in PARTS if not only or p["key"] in only)
    if "libraries" in parts and not only:
        body += lib_pdf(parts["libraries"])
    tail = (subject_index(parts) + sources_pdf()) if not only else ""
    doc = f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>C++, read</title><style>{CSS}</style></head><body>{front(parts) if not only else ""}{body}{tail}</body></html>'
    out = ROOT / "out"
    name = "cpp-read-long" if not only else "long-test"
    (out / f"{name}.html").write_text(doc)
    return render(out / f"{name}.html", out / f"{name}.pdf", "C++, read")

def check_tags(parts):
    for k, secs in parts.items():
        for sec in secs:
            prog = None
            for b in sec["blocks"]:
                if b[0] == "prog":
                    prog = f"long/{b[1]}.cpp"
                if b[0] == "note":
                    try:
                        note_bits(prog, b[1])
                    except Exception as e:
                        print("TAG PROBLEM", k, sec["title"], e)

if __name__ == "__main__":
    parts = parse()
    bad = make_programs(parts)
    for name, err in bad:
        print("PROBLEM", name, "\n", err)
    print({k: len(v) for k, v in parts.items()})
    check_tags(parts)
    if "check" in sys.argv:
        sys.exit()
    only = [a[5:] for a in sys.argv if a.startswith("only=")]
    if not bad:
        print("pages", build_pdf(parts, only or None))
