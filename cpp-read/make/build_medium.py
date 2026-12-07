import html, sys
sys.path.insert(0, "/home/claude/cpp")
from engine import *
from card_a import PARTS_A
from card_b import PARTS_B
from card_c import PARTS_C, WHY, SOURCES
from explain import EXPLAIN, READINGS
import build_short as S   # reuse its CSS

PARTS = PARTS_A + PARTS_B + PARTS_C
for n, p in enumerate(PARTS, 1):
    p["n"] = n
RUN = ROOT / "run"
KIND = {"c": ("k-c", "constructor"), "o": ("k-o", "operator function"), "d": ("k-d", "destructor")}

def output_of(fname):
    f = RUN / (fname[:-4] + ".out")
    return f.read_text().rstrip("\n") if f.exists() else ""

def line_ref(idx):
    n = [i + 1 for i in idx]
    if len(n) == 1:
        return f"line {n[0]}"
    if n == list(range(n[0], n[-1] + 1)):
        return f"lines {n[0]} to {n[-1]}"
    return "lines " + ", ".join(map(str, n))

def see_html(s):
    return "<br>".join(html.escape(l).replace("  ", "&nbsp; ") for l in s.split("\n"))

def listing(fname, marks=None):
    lines, _ = load(fname)
    marks = marks or {}
    body = "".join(f'<span class="ln {marks.get(i, "")}"><i>{i+1}</i>{h or " "}</span>' for i, h in enumerate(hl_lines("\n".join(lines))))
    return f'<div class="listing"><div class="fname">code/{fname}</div><pre>{body}</pre></div>'

# ---- diagrams (brand colours)
INK="#f4f2ee"; DIM="#9a9aa8"; LINE="#34343f"; G="#86f7a0"; P="#a78bfa"; R="#ff5a4d"; PANEL="#0d0d14"
def _obj(x,y,name,fields,w=150):
    h=24+24*len(fields)
    s=f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="6" fill="{PANEL}" stroke="{LINE}"/><text x="{x+10}" y="{y+16}" class="dn">{name}</text>'
    for n,(lab,val) in enumerate(fields):
        fy=y+24+24*n
        s+=f'<line x1="{x}" y1="{fy}" x2="{x+w}" y2="{fy}" stroke="{LINE}"/><text x="{x+10}" y="{fy+16}" class="df">{lab}</text>'
        s+= f'<circle cx="{x+w-14}" cy="{fy+12}" r="3.5" fill="{G}"/>' if val is None else f'<text x="{x+w-10}" y="{fy+16}" class="dv" text-anchor="end">{val}</text>'
    return s
def _cells(x,y,vals,cw=42,dead=False):
    s=""
    for n,v in enumerate(vals):
        s+=f'<rect x="{x+n*cw}" y="{y}" width="{cw}" height="28" fill="#15151d" stroke="{R if dead else G}" {"stroke-dasharray=\'3 3\'" if dead else ""}/><text x="{x+n*cw+cw/2}" y="{y+19}" class="dh" text-anchor="middle" fill="{DIM if dead else INK}">{v}</text>'
    return s
def _arrow(x1,y1,x2,y2):
    return f'<path d="M{x1},{y1} C{(x1+x2)/2},{y1} {(x1+x2)/2},{y2} {x2-7},{y2}" fill="none" stroke="{G}" stroke-width="1.4" marker-end="url(#ah)"/>'
def _lab(x,y,t,cls="dl"): return f'<text x="{x}" y="{y}" class="{cls}">{t}</text>'
def _svg(w,h,b):
    return f'<div class="fig"><svg viewBox="0 0 {w} {h}" width="{w}" height="{h}" xmlns="http://www.w3.org/2000/svg"><defs><marker id="ah" viewBox="0 0 10 10" refX="2" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{G}"/></marker></defs>{b}</svg></div>'

def diag_memory():
    b=_lab(0,12,"STATIC STORAGE")+_lab(190,12,"THE STACK")+_lab(410,12,"THE HEAP")
    b+=_obj(0,24,"whole program",[("mealsEverServed","0")],w=160)
    b+=_obj(190,24,"main's block",[("bowlGrams","50"),("heapGrams",None),("mealGrams",None)],w=170)
    b+=_cells(410,44,["45"])+_cells(410,96,["40","38","50"])
    b+=_arrow(346,84,410,58)+_arrow(346,108,410,110)
    b+=_lab(462,62,"one int, made by new","dnote")+_lab(546,114,"an array, made by new [ ]","dnote")
    b+=_lab(0,150,"lives until the program ends","dnote")+_lab(190,150,"dies at the closing brace","dnote")+_lab(410,150,"lives until delete","dnote")
    return _svg(700,160,b)

def diag_copy():
    b=_lab(0,12,"SHALLOW: THE COPY C++ WRITES")+_lab(360,12,"DEEP: THE COPY YOU WRITE")
    b+=_obj(0,24,"misatoBowl",[("grams",None)])+_obj(0,92,"penPenBowl",[("grams",None)])+_cells(230,70,["50"])
    b+=_arrow(136,60,230,80)+_arrow(136,128,230,90)+_lab(280,90,"two owners","dnote")
    x=360
    b+=f'<line x1="{x-20}" y1="4" x2="{x-20}" y2="150" stroke="{LINE}"/>'
    b+=_obj(x,24,"misatoBowl",[("grams",None)])+_obj(x,92,"penPenBowl",[("grams",None)])+_cells(x+230,46,["50"])+_cells(x+230,114,["50"])
    b+=_arrow(x+136,60,x+230,60)+_arrow(x+136,128,x+230,128)+_lab(x+280,65,"one owner","dnote")+_lab(x+280,133,"one owner","dnote")
    return _svg(700,152,b)

def diag_move():
    b=_lab(0,12,"BEFORE  std::move(misatoToy)")+_lab(360,12,"AFTER")
    b+=_obj(0,24,"misatoToy",[("address",None)])+_obj(0,92,"penPenToy",[("address","not made yet")],w=190)+_cells(250,36,["feather"],cw=74)
    b+=_arrow(136,60,250,50)
    x=360
    b+=f'<line x1="{x-20}" y1="4" x2="{x-20}" y2="150" stroke="{LINE}"/>'
    b+=_obj(x,24,"misatoToy",[("address","nullptr")])+_obj(x,92,"penPenToy",[("address",None)])+_cells(x+250,36,["feather"],cw=74)
    b+=_arrow(x+136,128,x+250,58)+_lab(x+250,84,"the Toy never moved","dnote")
    return _svg(700,152,b)

DIAG = {"memory": diag_memory, "special": diag_copy, "ownership": diag_move}

def notes(p):
    o = []
    for row in p["rows"]:
        kind = row[4] if len(row) > 4 else None
        kc, kl = KIND.get(kind, ("", ""))
        code, f, idx = use_code(p, row)
        if f:
            ref = line_ref(idx) if f == p["file"] else f"{f.split('/')[-1]}, {line_ref(idx)}"
        else:
            ref = ""
        alt = f'<pre class="use">{code}</pre>' if code else ""
        pill = f'<span class="pill {kc}">{kl}</span>' if kl else ""
        o.append(f'<div class="note {kc}"><div class="nhead"><code>{see_html(row[0])}</code></div>{pill}<p>{md(row[1])}</p><div class="ref">{ref}</div>{alt}</div>')
    return "".join(o)

def part_html(p):
    k = p["key"]
    o = [f'<section class="part mpart" id="{k}"><header><div class="kick">Part {p["n"]:02d}</div><h2>{html.escape(p["title"])}</h2></header>']
    o.append('<div class="explain">' + "".join(f"<p>{md(t)}</p>" for t in EXPLAIN[k]) + '</div>')
    if k in DIAG:
        o.append(DIAG[k]())
    if p.get("method"):
        o.append('<div class="rows">' + "".join(f'<div class="row step"><div class="stepn">{r[0]}</div><div class="what"><p>{md(r[1])}</p></div></div>' for r in p["rows"]) + '</div>')
        for title, code, steps in READINGS:
            o.append(f'<h3>{html.escape(title)}</h3><pre class="plain">{hl(code)}</pre><div class="reading">' + "".join(f'<div><span>{md(a)}</span><p>{md(b)}</p></div>' for a, b in steps) + '</div>')
    else:
        files = [p["file"]]
        for row in p["rows"]:
            _, f, _ = use_code(p, row)
            if f and f not in files:
                files.append(f)
        o.append('<h3>The program</h3>')
        for f in files:
            o.append(listing(f))
        out = output_of(p["file"])
        if out:
            o.append(f'<h4 class="outh">What it printed</h4><pre class="term">{html.escape(out)}</pre>')
        o.append('<h3>Line by line</h3><div class="notes">' + notes(p) + '</div>')
    o.append('<div class="watch"><h4>Watch for</h4><ul>' + "".join(f"<li>{md(t)}</li>" for t in p["traps"]) + '</ul></div>')
    o.append('<div class="three">'
             f'<div class="dom"><h4>In a Tesla</h4><p>{md(p["tesla"])}</p></div>'
             f'<div class="dom"><h4>In a plane</h4><p>{md(p["plane"])}</p></div>'
             f'<div class="dom"><h4>In a game engine</h4><p>{md(p["engine"])}</p></div></div>')
    o.append('<div class="two">'
             f'<div class="dom you"><h4>Where you would use it</h4><p>{md(p["you"])}</p></div>'
             f'<div class="dom you"><h4>Why the giants use it</h4><p>{md(p["giants"])}</p></div></div>')
    o.append('</section>')
    return "".join(o)

EXTRA = """
section.mpart { margin-top: 26pt; }
.explain { columns: 2; column-gap: 18pt; margin: 4pt 0 8pt; }
.explain p { font-size: 9.8pt; line-height: 1.5; color: #e6e4ee; margin-bottom: 6pt; break-inside: avoid; }
.listing { border: 1px solid #22222c; border-radius: 7pt; background: #0a0a10; margin: 4pt 0 8pt; overflow: hidden; }
.fname { font-family: "JetBrains Mono", monospace; font-size: 7pt; color: #9a9aa8; padding: 5pt 10pt; border-bottom: 1px solid #22222c; background: #0b0b11; }
.listing pre { margin: 0; padding: 6pt 0; font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; font-size: 7.3pt; line-height: 1.5; }
.ln { display: block; white-space: pre-wrap; word-break: break-word; padding-right: 8pt; padding-left: 34pt; text-indent: -34pt; }
.ln i { display: inline-block; width: 22pt; text-align: right; margin-right: 12pt; color: #4c4c5c; font-style: normal; text-indent: 0; }
pre.term { font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; font-size: 7.4pt; line-height: 1.5; background: #000; border: 1px solid #22222c; border-left: 2.5px solid #86f7a0; border-radius: 6pt; padding: 6pt 10pt; color: #c9f0c0; margin: 0 0 8pt; white-space: pre-wrap; break-inside: avoid; }
pre.plain { font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; font-size: 8pt; line-height: 1.5; background: #0b0b11; border: 1px solid #22222c; border-radius: 6pt; padding: 8pt 11pt; margin: 0 0 8pt; break-inside: avoid; }
.outh { margin-top: 2pt; }
.notes { columns: 2; column-gap: 14pt; }
.note { break-inside: avoid; border-top: 1px solid #1f1f29; border-left: 2.5px solid transparent; padding: 5pt 0 3pt 7pt; }
.note.k-c { border-left-color: #86f7a0; } .note.k-o { border-left-color: #a78bfa; } .note.k-d { border-left-color: #ff5a4d; }
.note .nhead code { background: none; padding: 0; font-size: 7.7pt; color: #fff; line-height: 1.45; display: block; word-break: break-word; }
.note p { font-size: 8.7pt; line-height: 1.42; color: #e2e0ea; margin: 2pt 0; }
.note .ref { font-family: "JetBrains Mono", monospace; font-size: 6.6pt; color: #86f7a0; letter-spacing: .03em; margin: 3pt 0 2pt; }
.note pre.use { margin-bottom: 4pt; }
.note .pill { margin: 2pt 0 1pt; }
.fig { margin: 4pt 0 10pt; padding: 10pt 12pt; background: #08080c; border: 1px solid #22222c; border-radius: 7pt; break-inside: avoid; }
.fig svg { max-width: 100%; height: auto; }
svg text { font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; }
svg .dn { font-size: 10px; fill: #f4f2ee; font-weight: 700; } svg .df { font-size: 10px; fill: #b4b4c2; } svg .dv { font-size: 10px; fill: #f4f2ee; }
svg .dh { font-size: 11px; font-weight: 700; } svg .dl { font-size: 8px; fill: #9a9aa8; letter-spacing: 1.3px; font-family: "Inter", sans-serif; font-weight: 700; }
svg .dnote { font-size: 9px; fill: #b4b4c2; font-family: "Inter", sans-serif; }
.reading div { border-top: 1px solid #1f1f29; padding: 5pt 0 2pt; display: grid; grid-template-columns: 38% 1fr; gap: 10pt; break-inside: avoid; }
.reading span code { font-size: 7.6pt; } .reading p { font-size: 9pt; margin: 0 0 3pt; }
h3 { break-after: avoid; }
"""

def cover():
    return S.front("the medium one",
        "The whole language, explained in English before every line of code. Each part: the idea, one real program about your cats, your cars or your lap times, what it printed, the program taken apart line by line, and where the idea earns its place in a Tesla, a plane and a game engine.",
        "English first. Then the whole program, numbered. Then what it printed when I ran it. Then a note for each construct, showing the lines it is about and their line numbers.")

def sources():
    return '<section class="part sources"><header><div class="kick">Sources</div><h2>Where the quoted rules come from</h2></header><ul class="srcs">' + \
        "".join(f'<li>{html.escape(t)}<br><span>{html.escape(u)}</span></li>' for t, u in SOURCES) + \
        '</ul><p class="fine">Programs were compiled with clang++ 18 and g++ 13 as C++20, and C++23 for the errors program. Every output shown is what the program printed on the test machine. The address printed by the memory program will be different on yours.</p></section>'

if __name__ == "__main__":
    doc = f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>C++, read</title><style>{S.CSS}{EXTRA}</style></head><body>{cover()}{"".join(part_html(p) for p in PARTS)}{sources()}</body></html>'
    out = ROOT / "out"
    (out / "cpp-read-medium.html").write_text(doc)
    n = render_pdf(out / "cpp-read-medium.html", out / "cpp-read-medium.pdf", "C++, read · the medium one")
    print("pages", n)
