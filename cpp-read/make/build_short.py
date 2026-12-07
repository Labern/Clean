import html, sys
sys.path.insert(0, "/home/claude/cpp")
from engine import *
from card_a import PARTS_A
from card_b import PARTS_B
from card_c import PARTS_C, WHY, SOURCES

PARTS = PARTS_A + PARTS_B + PARTS_C
for n, p in enumerate(PARTS, 1):
    p["n"] = n

KIND = {"c": ("k-c", "constructor"), "o": ("k-o", "operator function"), "d": ("k-d", "destructor")}

def see_html(s):
    return "<br>".join(html.escape(l).replace("  ", "&nbsp; ") for l in s.split("\n"))

def part_html(p):
    o = [f'<section class="part{" first" if p["n"] == 1 else ""}" id="{p["key"]}">']
    o.append('<div class="lead">')
    o.append(f'<header><div class="kick">Part {p["n"]:02d}</div><h2>{html.escape(p["title"])}</h2><p class="gist">{md(p["gist"])}</p></header>')
    o.append('' if p.get('method') else '<div class="rowhead"><span>You see</span><span>What it is</span><span>In use</span></div>')
    o.append('<div class="rows">')
    for rn, row in enumerate(p["rows"]):
        if rn == 1:
            o.append('</div></div><div class="rows rest">')
        kind = row[4] if len(row) > 4 else None
        kc, kl = KIND.get(kind, ("", ""))
        code, _, _ = use_code(p, row)
        pill = f'<span class="pill {kc}">{kl}</span>' if kl else ""
        if p.get("method"):
            o.append(f'<div class="row step"><div class="stepn">{row[0]}</div><div class="what"><p>{md(row[1])}</p></div></div>')
            continue
        o.append(f'<div class="row {kc}"><div class="see"><code>{see_html(row[0])}</code>{pill}</div><div class="what"><p>{md(row[1])}</p></div>')
        o.append(f'<div class="usec">' + (f'<pre class="use">{code}</pre>' if code else '') + '</div></div>')
    o.append('</div>')
    o.append('<div class="watch"><h4>Watch for</h4><ul>' + "".join(f"<li>{md(t)}</li>" for t in p["traps"]) + '</ul></div>')
    o.append('<div class="three">'
             f'<div class="dom"><h4>In a Tesla</h4><p>{md(p["tesla"])}</p></div>'
             f'<div class="dom"><h4>In a plane</h4><p>{md(p["plane"])}</p></div>'
             f'<div class="dom"><h4>In a game engine</h4><p>{md(p["engine"])}</p></div></div>')
    o.append('<div class="two">'
             f'<div class="dom you"><h4>Where you would use it</h4><p>{md(p["you"])}</p></div>'
             f'<div class="dom you"><h4>Why the giants use it</h4><p>{md(p["giants"])}</p></div></div>')
    if not p.get("method"):
        o.append(f'<p class="fileline">Every line in the right-hand boxes is taken from <code>code/{p["file"]}</code>, which was compiled and run.</p>')
    o.append('</section>')
    return "".join(o)

def front(which, sub, how_first, parts=None, heading="Twenty-two parts, each built on the ones before"):
    parts = parts or PARTS
    return f'''
<section class="cover">
  <div class="logo">{LOGO}</div>
  <div class="titleblock">
  <div class="kick">Training guide · {which} · written for Londaro</div>
  <h1>C++<span class="thin">, read.</span></h1>
  <p class="sub">{sub}</p>
  </div>
</section>
<section class="intro">
  <div class="kick">Why C++</div>
  <h2>Six reasons, and three places on the record</h2>
  <div class="why">{"".join(f'<div><b>{html.escape(a)}</b><span>{html.escape(b)}</span></div>' for a, b in WHY["reasons"])}</div>
  <div class="three facts">{"".join(f'<div class="dom"><h4>{a}</h4><p>{md(b)}</p><p class="src">{html.escape(c)}</p></div>' for a, b, c in WHY["facts"])}</div>
</section>
<section class="howsec">
  <div class="kick" style="margin-bottom:6pt">How to read this guide</div>
  <div class="howto">
    <div><h4>How each part works</h4><p>{how_first}</p></div>
    <div><h4>The colours</h4><p><span class="pill k-c">constructor</span> runs when an object is born. <span class="pill k-o">operator function</span> runs on an object that already exists. <span class="pill k-d">destructor</span> runs when it dies.</p></div>
    <div><h4>The three models</h4><p>The Tesla, plane and engine notes describe how software of that kind uses each idea. Where a published rule exists it is quoted and sourced on the last page. The companies' own code is not public, and none is shown.</p></div>
  </div>
</section>
<section class="contents">
  <div class="kick">The order</div>
  <h2>{heading}</h2>
  <ol class="toc">{"".join(f'<li><span class="tn">{p["n"]:02d}</span><span class="tt">{html.escape(p["title"])}</span></li>' for p in parts)}</ol>
  <p class="fine">Parts 3, 6, 8 and 10 are longer than the rest. They are the ones you asked for special attention on: starting values, memory, the special member functions, and ownership.</p>
</section>
'''

cover = front("the short one",
    "The whole language, one part at a time. What each thing is, the sentence it says aloud, one real line of it in use, and where it earns its place in a Tesla, a plane and a game engine.",
    "<b>Left:</b> the form as you will meet it. <b>Middle:</b> what it is. <b>Right:</b> a line of it at work, lifted from a program that was compiled and run. Then what to watch for, and where it is used.")

sources = '<section class="part sources"><header><div class="kick">Sources</div><h2>Where the quoted rules come from</h2></header><ul class="srcs">' + \
    "".join(f'<li>{html.escape(t)}<br><span>{html.escape(u)}</span></li>' for t, u in SOURCES) + \
    '</ul><p class="fine">Programs were compiled with clang++ 18 and g++ 13 as C++20, and C++23 where a part says so. Outputs quoted in the longer guides are the real outputs.</p></section>'

CSS = """
@font-face{font-family:"JetBrains Mono";font-weight:400;src:url("file:///home/claude/cpp/fonts/node_modules/@fontsource/jetbrains-mono/files/jetbrains-mono-latin-400-normal.woff2") format("woff2");}
@font-face{font-family:"JetBrains Mono";font-weight:500;src:url("file:///home/claude/cpp/fonts/node_modules/@fontsource/jetbrains-mono/files/jetbrains-mono-latin-500-normal.woff2") format("woff2");}
@font-face{font-family:"JetBrains Mono";font-weight:700;src:url("file:///home/claude/cpp/fonts/node_modules/@fontsource/jetbrains-mono/files/jetbrains-mono-latin-700-normal.woff2") format("woff2");}
@page { size: 198mm 140mm; margin: 11mm 9mm 10mm 9mm; }
* { box-sizing: border-box; }
html, body { background: #000; }
body { margin: 0; color: #f4f2ee; font-family: "Inter", "DejaVu Sans", sans-serif; font-size: 9.5pt; line-height: 1.46; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
p { margin: 0 0 5pt; }
b { font-weight: 650; color: #fff; }
i { color: #dcd6ff; font-style: italic; }
code { font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; font-size: 8pt; background: #17171f; padding: .5pt 3pt; border-radius: 3pt; color: #f1eff8; }
.kick { font-size: 7.4pt; letter-spacing: .22em; text-transform: uppercase; color: #ff3d2e; font-weight: 700; }
h1 { font-family: "Inter Display", "Inter", sans-serif; font-size: 70pt; line-height: .95; letter-spacing: -.045em; font-weight: 800; margin: 10pt 0 8pt; color: #fff; }
h1 .thin { font-weight: 250; color: #b9a5f5; }
.contents h2 { font-size: 21pt; }
h2 { font-family: "Inter Display", "Inter", sans-serif; font-size: 25pt; line-height: 1.08; letter-spacing: -.028em; font-weight: 740; margin: 4pt 0 7pt; color: #fff; }
h3 { font-family: "Inter Display", "Inter", sans-serif; font-size: 13pt; font-weight: 700; margin: 16pt 0 7pt; letter-spacing: -.01em; }
h4 { font-size: 6.8pt; letter-spacing: .18em; text-transform: uppercase; color: #a9a9b8; font-weight: 700; margin: 0 0 4pt; }
section { position: relative; margin-top: 22pt; }
section.contents, section.sources, section.intro { break-before: page; margin-top: 0; }
.lead, .howsec { break-inside: avoid; } .rows.rest { border-top: 0; }
section.cover { height: 110mm; display: flex; flex-direction: column; justify-content: space-between; }
section.intro h3 { margin-top: 12pt; }
header { break-inside: avoid; break-after: avoid; }
section.cover { break-before: auto; }
.cover .logo { width: 62mm; margin: 2mm 0 12mm; }
.cover .logo svg { width: 100%; height: auto; display: block; }
.cover .sub { font-size: 13.5pt; line-height: 1.42; color: #cfcbd9; max-width: 150mm; margin-bottom: 14pt; }
.howto { display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 8pt; margin: 10pt 0 2pt; }
.howto > div, .dom { border: 1px solid #262630; border-radius: 8pt; padding: 8pt 10pt 4pt; background: #0e0e15; position: relative; break-inside: avoid; }
.howto > div::before, .dom::before { content: ""; position: absolute; left: 10pt; right: 10pt; top: -1px; height: 1px; background: linear-gradient(90deg, transparent, #6a5acd 30%, #86f7a0 70%, transparent); opacity: .7; }
.why { display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 0 14pt; margin-bottom: 6pt; }
.why div { border-top: 1px solid #23232c; padding: 6pt 0 5pt; break-inside: avoid; }
.why b { display: block; font-size: 9.6pt; } .why span { color: #b8b6c4; font-size: 8.8pt; }
.three { display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 7pt; margin-top: 8pt; break-inside: avoid; }
.two { display: grid; grid-template-columns: 1fr 1fr; gap: 7pt; margin-top: 7pt; break-inside: avoid; }
.dom p { font-size: 8.6pt; line-height: 1.42; color: #dcdae6; }
.dom.you { background: #0d0b17; border-color: #2b2740; }
.dom .src { font-size: 7pt; color: #7d7d8a; }
header { position: relative; padding-bottom: 6pt; }
section.part > header { border-top: 1px solid #3a3350; padding-top: 12pt; }
.gist { font-size: 11pt; line-height: 1.45; color: #d6d3e0; max-width: 165mm; margin-bottom: 6pt; }
.rows { border-top: 1px solid #2a2a35; }
.row { display: grid; grid-template-columns: 25% 37% 1fr; gap: 9pt; padding: 4.5pt 0 2.5pt 7pt; border-bottom: 1px solid #1c1c25; border-left: 2.5px solid transparent; break-inside: avoid; }
.row.k-c { border-left-color: #86f7a0; background: #060f09; }
.row.k-o { border-left-color: #a78bfa; background: #0b0915; }
.row.k-d { border-left-color: #ff5a4d; background: #120706; }
.see code { background: none; padding: 0; font-size: 7.6pt; line-height: 1.5; word-break: break-word; color: #fff; display: block; }
.see .pill { margin-top: 3pt; }
.what p { margin-bottom: 2pt; font-size: 8.7pt; line-height: 1.4; color: #e2e0ea; }
pre.use { font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; font-size: 7.1pt; line-height: 1.5; margin: 0 0 2pt; padding: 3.5pt 6pt; background: #0b0b11; border: 1px solid #20202a; border-radius: 4pt; white-space: pre-wrap; word-break: break-word; color: #eceaf2; }
.row.step { grid-template-columns: 22pt 1fr; }
.rowhead { display: grid; grid-template-columns: 25% 37% 1fr; gap: 9pt; padding: 0 0 3pt 9.5pt; font-size: 6.4pt; letter-spacing: .18em; text-transform: uppercase; color: #7d7d8a; font-weight: 700; }
.stepn { font-family: "Inter Display", "Inter", sans-serif; font-size: 16pt; font-weight: 800; color: #86f7a0; line-height: 1.1; }
.pill { font-size: 5.9pt; font-weight: 800; letter-spacing: .09em; text-transform: uppercase; padding: 1.3pt 5pt; border-radius: 20pt; white-space: nowrap; display: inline-block; line-height: 1.4; }
.pill.k-c { background: #86f7a0; color: #06200d; } .pill.k-o { background: #a78bfa; color: #120a2e; } .pill.k-d { background: #ff5a4d; color: #2b0703; }
.watch { margin-top: 8pt; padding: 8pt 11pt 3pt; border-left: 2.5px solid #ff3d2e; background: #110605; break-inside: avoid; }
.watch h4 { color: #ff6a5e; }
.watch ul { margin: 0; padding-left: 12pt; } .watch li { font-size: 8.9pt; margin-bottom: 3pt; color: #e2e0ea; }
.fileline { font-size: 7.2pt; color: #74748a; margin-top: 6pt; } .fileline code { font-size: 6.9pt; background: none; color: #9a9ab0; }
.fine { font-size: 8.2pt; color: #8a8a9a; margin-top: 10pt; }
ol.toc { list-style: none; padding: 0; margin: 8pt 0 0; columns: 4; column-gap: 14pt; }
ol.toc li { display: flex; gap: 8pt; align-items: baseline; border-top: 1px solid #1f1f29; padding: 6.5pt 0; break-inside: avoid; }
.tn { font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; font-size: 8pt; color: #86f7a0; } .tt { font-size: 9.4pt; color: #fff; font-weight: 550; letter-spacing: -.005em; }
ul.srcs { list-style: none; padding: 0; } ul.srcs li { border-top: 1px solid #1f1f29; padding: 7pt 0; font-size: 9.2pt; } ul.srcs span { font-family: "JetBrains Mono", "DejaVu Sans Mono", monospace; font-size: 7.4pt; color: #9a8cff; }
""" + PYG

if __name__ == "__main__":
    doc = f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>C++, read</title><style>{CSS}</style></head><body>{cover}{"".join(part_html(p) for p in PARTS)}{sources}</body></html>'
    out = ROOT / "out"; out.mkdir(exist_ok=True)
    (out / "cpp-read-short.html").write_text(doc)
    n = render_pdf(out / "cpp-read-short.html", out / "cpp-read-short.pdf", "C++, read · the short one")
    print("pages", n)
