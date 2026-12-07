import html, sys, json
sys.path.insert(0, "/home/claude/cpp")
from engine import *
from card_a import PARTS_A
from card_b import PARTS_B
from card_c import PARTS_C, WHY, SOURCES
import build_medium as M

PARTS = PARTS_A + PARTS_B + PARTS_C
for n, p in enumerate(PARTS, 1):
    p["n"] = n
KIND = {"c": ("k-c", "constructor"), "o": ("k-o", "operator function"), "d": ("k-d", "destructor")}

LINK_FILES = False

THEMES = {
 "reading": "declaration definition statement expression line kinds assignment creation prototype",
 "values": "int integer whole number double float fraction bool char type const constexpr auto enum cast alias using size signed unsigned",
 "init": "initialisation initialization initialise initialize braces brackets equals starting value default list narrowing explicit vexing parse zero",
 "names": "namespace scope using static std lookup colons qualified",
 "references": "reference pointer nullptr null address star ampersand const arrow lvalue rvalue dangling",
 "memory": "stack heap new delete memory leak free store allocation array lifetime pool",
 "classes": "class struct member constructor private public this static method invariant",
 "special": "special member function copy move constructor assignment destructor rule of three five zero default delete operator= vector bowl",
 "operators": "operator overloading plus equals compare spaceship stream conversion literal",
 "ownership": "ownership raii resource acquisition initialisation unique_ptr shared_ptr weak_ptr smart pointer move make_unique",
 "inheritance": "inheritance virtual override base derived polymorphism abstract interface vtable dynamic_cast final slicing",
 "functions": "lambda function pointer callback std::function capture closure",
 "templates": "template generic typename concept variadic specialisation constexpr instantiation",
 "containers": "vector array string map unordered_map set container iterator span optional pair tuple deque",
 "algorithms": "sort find count accumulate algorithm range view transform erase remove",
 "text": "stream cout cin file format string print getline input output parse",
 "errors": "error exception throw try catch optional expected assert noexcept status",
 "building": "header include compile compiler link linker preprocessor macro define inline extern cmake build module",
 "machine": "byte bit sizeof alignment padding union cast undefined behaviour layout endian",
 "threads": "thread mutex atomic lock async concurrency race condition",
 "dialects": "old c style legacy typedef NULL malloc printf unreal UCLASS standard version",
 "realcode": "reading real code method steps signature",
 "libraries": "unreal sdl imgui qt library gui interface window actor",
}

KINDWORD = {"c": "Constructor.", "o": "Operator function.", "d": "Destructor."}
CARDNAME = {"tesla": "In a Tesla", "plane": "In a plane", "engine": "In a game engine", "you": "Where you would use it", "giants": "Why the giants use it"}
DEEP = {}

def deep_web(secs):
    """The deeper sections of the long guide, as web markup. Notes drive the code panel beside them."""
    import build_long as L
    o = []
    for sec in secs:
        o.append(f'<h3 class="deep">{md(sec["title"])}</h3>')
        blocks = sec["blocks"]; n = 0
        while n < len(blocks):
            b = blocks[n]
            if b[0] == "p":
                o.append(f'<p class="prose">{md(b[1])}</p>'); n += 1
            elif b[0] == "prog":
                fname = f"long/{b[1]}.cpp"
                shown = L.shown_name(b); plain = "text" in b[2]
                notes = []
                m = n + 1
                while m < len(blocks) and blocks[m][0] == "note":
                    _, tags, kind, text = blocks[m]
                    code, idx = L.note_bits(fname, tags)
                    lead = L.kind_lead(kind, text)
                    notes.append(f'<div class="ent" data-file="{fname}" data-lines="{",".join(map(str, idx))}"><p>{lead}{md(text)}</p><pre class="use">{code}</pre></div>')
                    m += 1
                if notes:
                    o.append('<div class="split"><div class="ents">' + "".join(notes) + '</div><aside class="code">' + panel(fname, "", shown, plain) + '</aside></div>')
                else:
                    o.append(panel(fname, "", shown, plain, solo=True))
                o.append(L.prog_note(b[2]))
                out = L.out_of(b[1])
                if out:
                    o.append(f'<h4 class="outh">What it printed</h4><pre class="term">{html.escape(out)}</pre>')
                n = m
            elif b[0] == "note":
                n += 1
            elif b[0] == "report":
                o.append(f'<h4 class="outh">{html.escape(b[1])}</h4><pre class="term">{html.escape(b[2])}</pre>'); n += 1
            elif b[0] == "watch":
                o.append('<div class="watch"><h4>Watch for</h4><ul>' + "".join(f"<li>{md(t)}</li>" for t in b[1]) + '</ul></div>'); n += 1
            elif b[0] == "card":
                grp = []
                while n < len(blocks) and blocks[n][0] == "card":
                    grp.append(f'<div class="dom"><h4>{CARDNAME[blocks[n][1]]}</h4><p>{md(blocks[n][2])}</p></div>'); n += 1
                o.append(f'<div class="cards {"three" if len(grp) == 3 else "two"}">' + "".join(grp) + '</div>')
    return "".join(o)

def long_tab():
    import build_long as L
    global DEEP
    DEEP = L.parse()
    L.make_programs(DEEP)
    nprog, nlines = L.counts(DEEP)
    with L.plain_diagrams():
        body = "".join(part_html(p, "l") for p in PARTS)
    lib = ""
    if "libraries" in DEEP:
        lib = (f'<section class="part" id="l-libraries" data-keys="{THEMES["libraries"]}"><header><h2 data-n="23">{html.escape(L.LIB["title"])}</h2></header>'
               + deep_web(DEEP["libraries"]) + '</section>')
    srcs = "".join(f'<li>{html.escape(t)}<br><a href="{u}">{html.escape(u)}</a></li>' for t, u in L.all_sources())
    head = ('<section class="cover small"><h2 class="big" data-n="00">The long one</h2>'
            f'<p class="sub">The whole language at full depth. {len(PARTS) + (1 if lib else 0)} parts, {nprog} programs, every one compiled and run, {nlines:,} lines of code. '
            'Each part: the idea in English, a real program and what it printed, every line taken apart, then the subtleties one at a time. Libraries come last.</p></section>')
    tail = ('<section class="part"><header><h2 data-n="→">Sources</h2></header><ul class="srcs">' + srcs + '</ul>'
            '<p class="fine">Programs were compiled with clang++ 18 and g++ 13 as C++20, and as C++23 where the build line says so. Every output shown is what the program printed on the test machine. Addresses will be different on yours.</p></section>')
    return head + body + lib + tail

def see_html(s):
    return "<br>".join(html.escape(l).replace("  ", "&nbsp; ") for l in s.split("\n"))

def panel(fname, pid, shown=None, plain=False, solo=False):
    lines, _ = load(fname)
    hls = [html.escape(l) for l in lines] if plain else hl_lines("\n".join(lines))
    body = "".join(f'<span class="ln" data-n="{i}"><i>{i+1}</i>{h or " "}</span>' for i, h in enumerate(hls))
    text = shown or f'code/{fname}'
    label = f'<a href="code/{fname}">{text}</a>' if LINK_FILES else text
    return f'<div class="file{" on solo" if solo else ""}" data-file="{fname}"><div class="fname">{label}</div><pre>{body}</pre></div>'

def part_html(p, mode="s"):
    files, o = [], []
    k = p["key"]
    def need(f):
        if f and f not in files:
            files.append(f)
    if not p.get("method"):
        need(p["file"])
    ents = []
    for row in p["rows"]:
        kind = row[4] if len(row) > 4 else None
        kc, kl = KIND.get(kind, ("", ""))
        pill = f'<span class="pill {kc}">{kl}</span>' if kl else ""
        if p.get("method"):
            ents.append(f'<div class="ent step"><div class="stepn">{row[0]}</div><p>{md(row[1])}</p></div>')
            continue
        code, f, idx = use_code(p, row)
        need(f)
        data = f' data-file="{f}" data-lines="{",".join(map(str, idx))}"' if f else ""
        use = f'<pre class="use">{code}</pre>' if code else ""
        cls = "use-alt" if (code and not f) else ""
        lead = ""
        if mode == "l":
            import build_long as L
            lead = L.kind_lead(kind, row[1])
        ents.append(f'<div class="ent {kc} {cls}"{data}><div class="see"><code>{see_html(row[0])}</code>{pill}</div><p>{lead}{md(row[1])}</p>{use}</div>')
    o.append(f'<section class="part" id="{mode}-{k}" data-keys="{THEMES.get(k, "")}"><header><div class="kick">Part {p["n"]:02d}</div><h2 data-n="{p["n"]:02d}">{html.escape(p["title"])}</h2><p class="gist">{md(p["gist"])}</p></header>')
    if mode in ("m", "l"):
        o.append('<div class="explain">' + "".join(f"<p>{md(t)}</p>" for t in M.EXPLAIN[k]) + '</div>')
        if k in M.DIAG:
            o.append(M.DIAG[k]())
        if files:
            o.append('<h3>The program, line by line</h3>')
    if files:
        o.append('<div class="split"><div class="ents">' + "".join(ents) + '</div><aside class="code">' + "".join(panel(f, p["key"]) for f in files) + '</aside></div>')
    else:
        o.append('<div class="ents solo">' + "".join(ents) + '</div>')
    if mode in ("m", "l") and not p.get("method"):
        out = M.output_of(p["file"])
        if out:
            o.append(f'<h4 class="outh">What it printed</h4><pre class="term">{html.escape(out)}</pre>')
    if mode in ("m", "l") and p.get("method"):
        for title, code, steps in M.READINGS:
            o.append(f'<h3>{html.escape(title)}</h3><pre class="plain">{hl(code)}</pre><div class="reading">' + "".join(f'<div><span>{md(a)}</span><p>{md(b)}</p></div>' for a, b in steps) + '</div>')
    o.append('<div class="watch"><h4>Watch for</h4><ul>' + "".join(f"<li>{md(t)}</li>" for t in p["traps"]) + '</ul></div>')
    if mode == "l":
        o.append(deep_web(DEEP.get(k, [])))
        o.append('<h3 class="deep">Where it is used</h3>')
    o.append('<div class="cards three">'
             f'<div class="dom"><h4>In a Tesla</h4><p>{md(p["tesla"])}</p></div>'
             f'<div class="dom"><h4>In a plane</h4><p>{md(p["plane"])}</p></div>'
             f'<div class="dom"><h4>In a game engine</h4><p>{md(p["engine"])}</p></div></div>')
    o.append('<div class="cards two">'
             f'<div class="dom you"><h4>Where you would use it</h4><p>{md(p["you"])}</p></div>'
             f'<div class="dom you"><h4>Why the giants use it</h4><p>{md(p["giants"])}</p></div></div>')
    o.append('</section>')
    return "".join(o)

def build(medium_html=None, long_html=None, out_name="index.html", pdfs=()):
    global LINK_FILES
    LINK_FILES = bool(pdfs)
    why = "".join(f'<div><b>{html.escape(a)}</b><span>{html.escape(b)}</span></div>' for a, b in WHY["reasons"])
    facts = "".join(f'<div class="dom"><h4>{a}</h4><p>{md(b)}</p><p class="src">{html.escape(c)}</p></div>' for a, b, c in WHY["facts"])
    toc = "".join(f'<a href="#s-{p["key"]}" data-jump="{p["key"]}"><span>{p["n"]:02d}</span>{html.escape(p["title"])}</a>' for p in PARTS)
    srcs = "".join(f'<li>{html.escape(t)}<br><a href="{u}">{html.escape(u)}</a></li>' for t, u in SOURCES)
    pending = lambda name, what: f'<section class="pending"><div class="kick">{name}</div><h2>Being built</h2><p class="gist">{what}</p></section>'
    if medium_html == "auto":
        medium_html = ('<section class="cover small"><div class="kick">The medium one</div><h2 class="big">English first, then the program</h2>'
                       '<p class="sub">Each part: the idea in plain English, one real program about your cats, your cars or your lap times, the program taken apart line by line as you scroll, what it printed when it ran, and where the idea earns its place in a Tesla, a plane and a game engine.</p></section>'
                       + "".join(part_html(p, "m") for p in PARTS))
    medium = medium_html or pending("The medium one", "About 50 pages. Every part explained in English before its code, with one real program and what it printed. It will appear in this tab when it is finished.")
    long_ = long_html or pending("The long one", "About 150 pages, with a libraries part at the end. Every part at full depth. It will appear in this tab, part by part, as each is finished.")
    page = f'''<!DOCTYPE html>
<html lang="en-GB"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>C++, read</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;650;750;800&family=JetBrains+Mono:wght@400;500;700&display=swap" rel="stylesheet">
<style>:root{{--s:1}}{scaled(CSS)}{PHONE}{PYG}{long_look() if long_html else ""}</style>
<script>(function(){{var s=[{",".join(str(v) for v in SIZES)}],i=0;try{{i=+localStorage.getItem('cppread-size')||0}}catch(e){{}}var v=s[i]||1,d=document.documentElement;d.style.setProperty('--s',v);d.dataset.size=s[i]?i:0;if(window.innerWidth<900*v)d.classList.add('narrow')}})()</script></head><body>
<nav class="top"><div class="logo">{LOGO}</div><div class="tabs" role="tablist">
<button data-tab="short" class="on">Short</button><button data-tab="medium">Medium</button><button data-tab="long">Long</button></div>
<label class="size" title="Text size"><span class="sm">A</span><input id="size" type="range" min="0" max="3" step="1" value="0" aria-label="Text size"><span class="lg">A</span></label>
{('<a class="pdf" id="pdflink" data-have="' + ",".join(pdfs) + '" href="#">PDF</a>') if pdfs else ""}<details class="jump"><summary>Search</summary><div class="jumpbox"><input id="q" type="search" placeholder="templates, int, class, enum" autocomplete="off" spellcheck="false" aria-label="Search by subject"><div class="jumplist" id="results">{toc}</div></div></details></nav>
<main>
<div class="tab on" id="tab-short">
<section class="cover"><div class="kick">Training guide · written for Londaro</div><h1>C++<span class="thin">, read.</span></h1>
<p class="sub">The whole language, one part at a time. What each thing is, the sentence it says aloud, a real line of it in use, and where it earns its place in a Tesla, a plane and a game engine.</p>
<p class="how"><b>How this page works.</b> As you scroll, the note you are reading lights up its lines in the program beside it. Every program was compiled and run. <span class="pill k-c">constructor</span> runs when an object is born, <span class="pill k-o">operator function</span> on one that already exists, <span class="pill k-d">destructor</span> when it dies.</p>
<h3>Why C++</h3><div class="why">{why}</div><div class="cards three">{facts}</div></section>
{"".join(part_html(p, "s") for p in PARTS)}
<section class="part"><header><div class="kick">Sources</div><h2>Where the quoted rules come from</h2></header><ul class="srcs">{srcs}</ul>
<p class="fine">The Tesla, plane and engine notes describe how software of that kind uses each idea. Where a published rule exists it is quoted. The companies' own code is not public, and none is shown. Programs were compiled with clang++ 18 and g++ 13.</p></section>
</div>
<div class="tab" id="tab-medium">{medium}</div>
<div class="tab" id="tab-long">{long_}</div>
</main>
<footer>★★★★★ × PARADOX™ is a trademark of PARADOXICA Ltd., a company registered in England and Wales, Company no. 17145296</footer>
<script>{JS}</script></body></html>'''
    out = ROOT / "out" / out_name
    out.write_text(page)
    return out

SCALE = 1.5   # he asked for type at 150% of Chrome's 100%: every pixel length is multiplied, so the layout is the one he saw zoomed

SIZES = (1, 1.17, 1.33, 1.5)   # the slider's four notches: how it was first, up to 150%

def scaled(css):
    """Every pixel length is multiplied by --s when the page is shown, so the slider changes the size of everything
    and the layout stays in proportion. The narrow-screen rules hang on a class the script sets, because a media
    query cannot read --s."""
    import re
    def narrow(m):
        out = []
        for sel, body in re.findall(r"([^{}]+)\{([^{}]*)\}", m.group(1)):
            parts = []
            for one in sel.split(","):
                one = one.strip()
                parts.append("html.narrow" + one[4:] if one.startswith("html") else "html.narrow " + one)
            out.append(",".join(parts) + "{" + body + "}")
        return "".join(out)
    css = re.sub(r"@media \(max-width:900px\)\{((?:[^{}]+\{[^{}]*\})+)\}", narrow, css)
    return re.sub(r"(\d*\.?\d+)px", lambda m: f"calc({m.group(1)}px*var(--s))", css)

PHONE = 'svg text{font-family:"JetBrains Mono",monospace}svg .dn{font-size:10px;fill:#f4f2ee;font-weight:700}svg .df{font-size:10px;fill:#b4b4c2}svg .dv{font-size:10px;fill:#f4f2ee}svg .dh{font-size:11px;font-weight:700}svg .dl{font-size:8px;fill:#9a9aa8;letter-spacing:1.3px;font-family:Inter,sans-serif;font-weight:700}svg .dnote{font-size:9px;fill:#b4b4c2;font-family:Inter,sans-serif}'

LOOK_LONG = """
#tab-long{font-family:"DM Sans",-apple-system,BlinkMacSystemFont,"Helvetica Neue",Arial,sans-serif;color:#D0D1D2}
#tab-long b{font-weight:600}#tab-long i{color:inherit}
#tab-long code,#tab-long pre,#tab-long .fname{font-family:Menlo,Monaco,"SF Mono","DejaVu Sans Mono",monospace;font-variant-ligatures:none}
#tab-long code{background:#161B22;box-shadow:inset 0 0 0 1px #30363D;color:#E6EDF3}
#tab-long pre code,#tab-long .see code{background:none;box-shadow:none}
#tab-long section.part,#tab-long section.cover{background:none;border-top:0}
#tab-long section.part{padding-top:88px;margin-top:0}
#tab-long .kick{display:none}
#tab-long h2{font-weight:500;letter-spacing:-.02em;padding-bottom:14px;border-bottom:1px solid #fff;display:flex;align-items:baseline;gap:16px;margin-bottom:.7em}
#tab-long h2::before{content:attr(data-n);font:500 13px Menlo,Monaco,monospace;color:#8E8E8E;letter-spacing:.04em}
#tab-long h3{font-weight:500;letter-spacing:-.01em}
#tab-long h3.deep{margin-top:2.8em;padding-top:1.3em;border-top:1px solid #2A2A2A}
#tab-long h4{color:#8E8E8E;font-weight:600;letter-spacing:.07em}
#tab-long .gist,#tab-long .sub{color:#D0D1D2}
#tab-long .explain{columns:1;max-width:1080px}#tab-long .explain p,#tab-long p.prose{color:#D0D1D2;max-width:74ch;font-size:16px;line-height:1.62;margin:0 0 .85em}
#tab-long .ent{background:none;border:1px solid #2A2A2A;border-radius:14px;box-shadow:none}
#tab-long .ent.on{background:none;border-color:#fff;box-shadow:none}
#tab-long .ent p{color:#D0D1D2}
#tab-long .pill{display:none}
#tab-long .file{background:#0D1117;border-color:#30363D;box-shadow:none;border-radius:10px}
#tab-long .file.solo{max-width:1080px;margin:10px 0 14px}#tab-long .file.solo pre{max-height:none}
#tab-long .fname{background:#0D1117;border-bottom-color:#30363D;color:#8E8E8E}
#tab-long .ln i{color:#6E7681}
#tab-long .ln.hit{background:rgba(255,255,255,.1);border-left-color:#fff}
#tab-long pre.use,#tab-long pre.plain{background:#0D1117;border-color:#30363D;color:#E6EDF3}
#tab-long pre.term{background:#0D1117;border:1px solid #30363D;color:#E6EDF3;border-radius:8px}
#tab-long .watch{background:none;border-left:0;padding:0;border-radius:0;max-width:74ch}#tab-long .watch h4{color:#8E8E8E}#tab-long .watch li{color:#D0D1D2}
#tab-long .dom,#tab-long .dom.you{background:none;border:1px solid #2A2A2A}#tab-long .dom::before{display:none}#tab-long .dom p{color:#D0D1D2}
#tab-long .fig{background:none;border-color:#2A2A2A}
#tab-long .stepn{color:#fff}
#tab-long ul.srcs a{color:#D0D1D2}
#tab-long .fine{color:#8E8E8E;max-width:74ch}
"""

def long_look():
    import build_long as L
    tokens = L.GH.replace(".gh ", "#tab-long ")
    return L.FONTFACE + scaled(LOOK_LONG) + tokens

CSS = """
:root{--bg:#000;--ink:#f4f2ee;--dim:#9a9aa8;--line:#22222c;--panel:#0b0b11;--green:#86f7a0;--purple:#a78bfa;--red:#ff3d2e}
*{box-sizing:border-box}html{scroll-behavior:smooth;scroll-padding-top:70px}
body{margin:0;background:var(--bg);color:var(--ink);font-family:Inter,-apple-system,"SF Pro Text",system-ui,sans-serif;font-size:16px;line-height:1.55;-webkit-font-smoothing:antialiased}
@media (prefers-reduced-motion:reduce){*,*::before,*::after{animation:none!important;transition:none!important}html{scroll-behavior:auto}}
b{font-weight:650;color:#fff}i{color:#dcd6ff}p{margin:0 0 .6em}
code,pre{font-family:"JetBrains Mono",ui-monospace,"SF Mono",Menlo,monospace}
code{font-size:.84em;background:#17171f;padding:.08em .38em;border-radius:5px;color:#f1eff8}
nav.top{position:sticky;top:0;z-index:20;display:flex;align-items:center;gap:18px;padding:10px clamp(14px,4vw,40px);background:rgba(0,0,0,.72);backdrop-filter:saturate(160%) blur(18px);-webkit-backdrop-filter:saturate(160%) blur(18px);border-bottom:1px solid var(--line)}
nav .logo{width:150px;flex:none}nav .logo svg{width:100%;height:auto;display:block}
.tabs{display:flex;gap:4px;background:#101018;border:1px solid var(--line);border-radius:999px;padding:3px;margin-left:auto}
.tabs button{font:inherit;font-size:13px;font-weight:650;letter-spacing:.02em;color:var(--dim);background:none;border:0;border-radius:999px;padding:6px 16px;cursor:pointer;transition:background .2s,color .2s}
.tabs button.on{background:linear-gradient(180deg,#6a5acd,#594992);color:#fff;box-shadow:0 0 18px rgba(106,90,205,.55)}
.jump{position:relative}.jump summary{list-style:none;cursor:pointer;font-size:13px;font-weight:650;color:var(--dim);padding:6px 12px;border:1px solid var(--line);border-radius:999px}
.jump summary::-webkit-details-marker{display:none}
.size{display:flex;align-items:center;gap:8px;color:var(--dim);font-weight:650;line-height:1}.size .sm{font-size:12px}.size .lg{font-size:19px}.size input{width:88px;accent-color:#fff;margin:0}
a.pdf{font-size:13px;font-weight:650;color:var(--dim);padding:6px 12px;border:1px solid var(--line);border-radius:999px;text-decoration:none}a.pdf:hover{color:#fff}.fname a{color:inherit}
.jumpbox{position:absolute;right:0;top:42px;width:min(400px,92vw);background:#0b0b11;border:1px solid var(--line);border-radius:14px;padding:8px;box-shadow:0 20px 60px rgba(0,0,0,.8)}
.jumpbox input{width:100%;font:inherit;font-size:15px;color:#fff;background:#000;border:1px solid #3a3a46;border-radius:9px;padding:9px 12px;margin-bottom:6px;outline:none}.jumpbox input:focus{border-color:#fff}
.jumplist{max-height:62vh;overflow:auto}.jumplist a.hit{display:block}.jumplist a.hit small{display:block;font-size:11px;color:var(--dim);letter-spacing:.04em}.jumplist a.hit code{font-size:12px;background:none;padding:0;color:#cfcfe0}.jumplist .none{padding:10px;color:var(--dim);font-size:14px}
.jumplist a{display:flex;gap:12px;padding:8px 10px;border-radius:8px;color:var(--ink);text-decoration:none;font-size:14px}.jumplist a:hover{background:#17171f}
.jumplist span{font-family:"JetBrains Mono",monospace;font-size:12px;color:var(--green)}
main{max-width:1320px;margin:0 auto;padding:0 clamp(14px,4vw,40px) 80px}
.tab{display:none}.tab.on{display:block}
.kick{font-size:11px;letter-spacing:.24em;text-transform:uppercase;color:var(--red);font-weight:750}
h1{font-size:clamp(64px,13vw,150px);line-height:.92;letter-spacing:-.05em;font-weight:800;margin:.18em 0 .16em;color:#fff}
h1 .thin{font-weight:300;background:linear-gradient(90deg,#a78bfa,#86f7a0);-webkit-background-clip:text;background-clip:text;color:transparent}
h2{font-size:clamp(28px,4.4vw,46px);line-height:1.06;letter-spacing:-.03em;font-weight:750;margin:.2em 0 .35em;color:#fff}
h3{font-size:20px;font-weight:700;margin:1.8em 0 .7em;letter-spacing:-.01em}
h4{font-size:10.5px;letter-spacing:.2em;text-transform:uppercase;color:#a9a9b8;font-weight:750;margin:0 0 .6em}
.cover{padding:8vh 0 2vh;background:radial-gradient(70% 55% at 85% 0%,rgba(89,73,146,.5),transparent 70%)}
.sub{font-size:clamp(18px,2.2vw,24px);line-height:1.42;color:#cfcbd9;max-width:46em}
.how{max-width:52em;color:#cfcbd9;border-left:2px solid var(--purple);padding-left:16px;margin-top:1.4em}
.why{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:0 28px}
.why div{border-top:1px solid var(--line);padding:12px 0}.why b{display:block}.why span{color:#b8b6c4;font-size:14.5px}
section.part,section.pending{padding-top:64px;margin-top:40px;border-top:1px solid #3a3350;background:radial-gradient(50% 320px at 100% 0%,rgba(89,73,146,.38),transparent 70%)}
.gist{font-size:clamp(17px,1.7vw,20px);line-height:1.5;color:#d6d3e0;max-width:50em;margin-bottom:1.4em}
.split{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1.05fr);gap:28px;align-items:start}
.ents{display:flex;flex-direction:column;gap:8px}
.ent{border:1px solid var(--line);border-left:3px solid #2e2e3a;border-radius:10px;padding:13px 16px 8px;background:#07070b;transition:border-color .25s,background .25s,box-shadow .25s;cursor:pointer}
.ent p{font-size:15px;color:#e2e0ea;margin-bottom:.45em}
.ent .see{margin-bottom:8px}.ent .see code{display:block;background:none;padding:0;font-size:13.5px;line-height:1.5;color:#fff;font-weight:500}
.ent.on{background:#0e0d17;border-color:#4a4370;border-left-color:var(--purple);box-shadow:0 0 0 1px rgba(167,139,250,.18),0 10px 40px rgba(89,73,146,.25)}
.ent.k-c{border-left-color:rgba(134,247,160,.55)}.ent.k-o{border-left-color:rgba(167,139,250,.6)}.ent.k-d{border-left-color:rgba(255,90,77,.6)}
.ent.k-c.on{border-left-color:var(--green)}.ent.k-d.on{border-left-color:#ff5a4d}
.ent.step{display:grid;grid-template-columns:44px 1fr;cursor:default}.stepn{font-size:30px;font-weight:800;color:var(--green);line-height:1}
pre.use{font-size:12.5px;line-height:1.55;margin:4px 0 8px;padding:9px 12px;background:var(--panel);border:1px solid var(--line);border-radius:8px;white-space:pre-wrap;word-break:break-word;display:none}
.ent.use-alt pre.use{display:block}
aside.code{position:sticky;top:66px;max-height:calc(100vh - 82px);display:flex;flex-direction:column}
.file{display:none;flex-direction:column;min-height:0;border:1px solid var(--line);border-radius:12px;background:linear-gradient(180deg,#0d0d14,#07070b);overflow:hidden;box-shadow:0 30px 80px rgba(0,0,0,.6)}
.file.on{display:flex}
.fname{font-family:"JetBrains Mono",monospace;font-size:12px;color:var(--dim);padding:9px 14px;border-bottom:1px solid var(--line);background:#0b0b11}
.file pre{margin:0;padding:10px 0;overflow:auto;font-size:12.6px;line-height:1.62;flex:1}
.ln{display:block;padding:0 14px 0 0;border-left:3px solid transparent;white-space:pre;opacity:.42;transition:opacity .25s,background .25s}
.ln i{display:inline-block;width:38px;text-align:right;margin-right:14px;color:#4c4c5c;font-style:normal;user-select:none}
.file.lit .ln{opacity:.5}.file:not(.lit) .ln{opacity:1}
.ln.hit{opacity:1!important;background:linear-gradient(90deg,rgba(167,139,250,.22),rgba(167,139,250,.05));border-left-color:var(--purple)}
.pill{font-family:Inter,system-ui,sans-serif;font-size:9.5px;font-weight:800;letter-spacing:.09em;text-transform:uppercase;padding:2px 8px;border-radius:99px;white-space:nowrap;display:inline-block;line-height:1.5;vertical-align:middle}
.pill.k-c{background:var(--green);color:#06200d}.pill.k-o{background:var(--purple);color:#120a2e}.pill.k-d{background:#ff5a4d;color:#2b0703}
.see .pill{margin-top:7px}
.watch{margin-top:22px;padding:16px 20px 8px;border-left:3px solid var(--red);background:linear-gradient(90deg,rgba(255,61,46,.08),transparent 60%);border-radius:0 10px 10px 0}
.watch h4{color:#ff6a5e}.watch ul{margin:0;padding-left:18px}.watch li{margin-bottom:.45em;color:#e2e0ea;font-size:15px}
.cards{display:grid;gap:12px;margin-top:14px}.cards.three{grid-template-columns:repeat(auto-fit,minmax(240px,1fr))}.cards.two{grid-template-columns:repeat(auto-fit,minmax(300px,1fr))}
.dom{position:relative;border:1px solid #262630;border-radius:14px;padding:16px 18px 8px;background:linear-gradient(180deg,#111118,#08080c)}
.dom::before{content:"";position:absolute;left:18px;right:18px;top:-1px;height:1px;background:linear-gradient(90deg,transparent,#6a5acd 30%,#86f7a0 70%,transparent);opacity:.75}
.dom p{font-size:14.5px;color:#dcdae6}.dom.you{background:linear-gradient(180deg,#0f0d1a,#07060c);border-color:#2b2740}.dom .src{font-size:12px;color:#7d7d8a}
.explain{max-width:1080px;columns:2;column-gap:36px;margin:0 0 22px}.explain p{font-size:16px;line-height:1.6;color:#e6e4ee;margin:0 0 .8em;break-inside:avoid}
.cover.small{padding:6vh 0 0}.big{font-size:clamp(34px,6vw,72px)}
.fig{margin:8px 0 26px;padding:20px 22px;background:#08080c;border:1px solid var(--line);border-radius:12px;max-width:1080px}.fig svg{width:100%;height:auto;display:block}
.outh{margin:22px 0 8px}
pre.term{font-size:13px;line-height:1.55;background:#000;border:1px solid var(--line);border-left:3px solid var(--green);border-radius:8px;padding:12px 16px;color:#c9f0c0;margin:0 0 10px;white-space:pre-wrap;word-break:break-word;max-width:1080px}
pre.plain{font-size:13.5px;line-height:1.55;background:var(--panel);border:1px solid var(--line);border-radius:10px;padding:14px 18px;margin:0 0 12px;white-space:pre-wrap;word-break:break-word;max-width:1080px}
.reading{max-width:1080px}.reading div{border-top:1px solid var(--line);padding:10px 0 4px;display:grid;grid-template-columns:38% 1fr;gap:18px}.reading p{font-size:15px;margin:0 0 .4em}
ul.srcs{list-style:none;padding:0}ul.srcs li{border-top:1px solid var(--line);padding:12px 0}ul.srcs a{font-family:"JetBrains Mono",monospace;font-size:12.5px;color:#9a8cff;word-break:break-all}
.fine{font-size:13.5px;color:#8a8a9a;max-width:60em}
footer{border-top:1px solid var(--line);padding:26px clamp(14px,4vw,40px) 40px;color:#6d6d7c;font-size:12px;text-align:center}
@media (max-width:900px){.explain{columns:1}.reading div{grid-template-columns:1fr;gap:4px}.split{grid-template-columns:1fr}aside.code{display:none}pre.use{display:block}nav.top{gap:6px;padding:8px 10px;flex-wrap:wrap}.jumpbox{position:fixed;left:8px;right:8px;top:92px;width:auto}nav .logo{width:84px}.tabs{margin-left:0}html{scroll-padding-top:110px}.tabs button{padding:5px 9px;font-size:12px}.jump summary{padding:5px 9px;font-size:12px}}
"""

JS = r"""
(function(){
  var SIZES=[1,1.17,1.33,1.5], root=document.documentElement, sizeEl=document.getElementById('size');
  function fit(){ var v=SIZES[+root.dataset.size||0]||1; root.classList.toggle('narrow', window.innerWidth<900*v) }
  function setSize(i,save){
    i=Math.max(0,Math.min(SIZES.length-1,+i||0));
    var mark=null, marks=document.querySelectorAll('.tab.on .ent.on'), best=1e9;
    marks.forEach(function(e){var r=e.getBoundingClientRect(); if(r.width&&Math.abs(r.top)<best){best=Math.abs(r.top);mark=e}});
    var before=mark?mark.getBoundingClientRect().top:0;
    root.dataset.size=i; root.style.setProperty('--s',SIZES[i]); fit();
    if(sizeEl) sizeEl.value=i;
    if(save){try{localStorage.setItem('cppread-size',i)}catch(e){}}
    if(mark){ window.scrollBy({top:mark.getBoundingClientRect().top-before,behavior:'instant'}) }
    if(typeof onScroll==='function') onScroll();
  }
  if(sizeEl){ sizeEl.value=+root.dataset.size||0; sizeEl.addEventListener('input',function(){setSize(sizeEl.value,true)}) }
  window.addEventListener('resize',fit);
  var tabs=document.querySelectorAll('.tabs button');
  function show(name){
    if(!document.getElementById('tab-'+name)) name='short';
    tabs.forEach(function(b){b.classList.toggle('on',b.dataset.tab===name)});
    document.querySelectorAll('.tab').forEach(function(t){t.classList.toggle('on',t.id==='tab-'+name)});
    try{localStorage.setItem('cppread-tab',name)}catch(e){}
    var pl=document.getElementById('pdflink'); if(pl){var have=(pl.dataset.have||'').split(',').indexOf(name)>=0; pl.style.display=have?'':'none'; pl.href='cpp-read-'+name+'.pdf';}
  }
  tabs.forEach(function(b){b.addEventListener('click',function(){show(b.dataset.tab);window.scrollTo(0,0)})});
  var saved=null;try{saved=localStorage.getItem('cppread-tab')}catch(e){}
  var h=(location.hash||'').slice(1);
  if(h==='short'||h==='medium'||h==='long'){show(h)}else if(saved&&!h){show(saved)}else{show('short')}
  function go(target, ent){
    var tab=target.closest('.tab'); if(tab) show(tab.id.replace('tab-',''));
    var d=document.querySelector('details.jump'); if(d) d.open=false;
    target.scrollIntoView({behavior:'instant',block:ent?'center':'start'});
    if(ent&&target.dataset.file) activate(target);
  }
  function bindJumps(){
    document.querySelectorAll('[data-jump]').forEach(function(a){a.onclick=function(ev){
      var on=document.querySelector('.tab.on'); var pre=on?on.id.charAt(4):'s';
      var target=document.getElementById(pre+'-'+a.dataset.jump)||document.getElementById('s-'+a.dataset.jump); if(!target) return;
      ev.preventDefault(); go(target,false);
    }});
  }
  bindJumps();
  var q=document.getElementById('q'), res=document.getElementById('results'), partsHTML=res?res.innerHTML:'', hits=[];
  function norm(t){return (t||'').toLowerCase().replace(/\s+/g,' ')}
  function stem(w){return (w.length>3&&w.slice(-1)==='s')?w.slice(0,-1):w}
  function has(text,w){var i=text.indexOf(w); while(i>=0){ if(i===0||!/[a-z0-9_]/.test(text.charAt(i-1))) return true; i=text.indexOf(w,i+1);} return false}
  function index(){
    var tab=document.querySelector('.tab.on'); if(tab._idx) return tab._idx; var items=[];
    tab.querySelectorAll('section.part').forEach(function(sec){
      var h=sec.querySelector('h2'); if(!h) return; var title=h.textContent;
      items.push({el:sec,ent:false,kind:'Part',label:title,see:'',strong:norm(title+' '+(sec.dataset.keys||'')),text:'',w:6});
      sec.querySelectorAll('h3').forEach(function(h3){items.push({el:h3,ent:false,kind:title,label:h3.textContent,see:'',strong:norm(h3.textContent),text:'',w:4})});
      sec.querySelectorAll('.ent').forEach(function(e){
        var c=e.querySelector('.see code'), p=e.querySelector('p'), b=p&&p.querySelector('b');
        var see=c?c.innerText.split('\n')[0]:'';
        var label=b?b.textContent.replace(/[.:]$/,''):(p?p.textContent.slice(0,70):see);
        items.push({el:e,ent:true,kind:title,label:label,see:see,strong:norm((c?c.innerText:'')+' '+(b?b.textContent:'')),text:norm(p?p.textContent:''),w:3});
      });
    });
    tab._idx=items; return items;
  }
  function esc(t){return t.replace(/&/g,'&amp;').replace(/</g,'&lt;')}
  function search(){
    var words=norm(q.value).split(' ').filter(Boolean).map(stem);
    if(!words.length){res.innerHTML=partsHTML; bindJumps(); hits=[]; return}
    var out=[];
    index().forEach(function(it){
      var score=0;
      for(var i=0;i<words.length;i++){ if(has(it.strong,words[i])) score+=it.w; else if(has(it.text,words[i])) score+=1; else {score=-1;break} }
      if(score>0) out.push([score,it]);
    });
    out.sort(function(a,b){return b[0]-a[0]}); out=out.slice(0,40); hits=out.map(function(x){return x[1]});
    if(!out.length){res.innerHTML='<div class="none">Nothing found in this tab.</div>'; return}
    res.innerHTML=hits.map(function(it,n){return '<a class="hit" href="#" data-hit="'+n+'"><small>'+esc(it.kind)+'</small>'+esc(it.label)+(it.see?' <code>'+esc(it.see)+'</code>':'')+'</a>'}).join('');
    res.querySelectorAll('[data-hit]').forEach(function(a){a.onclick=function(ev){ev.preventDefault(); var it=hits[+a.dataset.hit]; go(it.el,it.ent)}});
  }
  if(q){
    q.addEventListener('input',search);
    q.addEventListener('keydown',function(ev){ if(ev.key==='Enter'&&hits.length){ev.preventDefault(); go(hits[0].el,hits[0].ent)} });
    document.querySelector('details.jump').addEventListener('toggle',function(){ if(this.open){q.focus(); q.select()} });
    document.addEventListener('keydown',function(ev){ if(ev.key==='/'&&document.activeElement!==q){ev.preventDefault(); document.querySelector('details.jump').open=true} });
  }

  function activate(ent){
    var part=ent.closest('section'); if(!part) return;
    part.querySelectorAll('.ent.on').forEach(function(e){e.classList.remove('on')});
    ent.classList.add('on');
    var f=ent.dataset.file; if(!f) return;
    var scope=ent.closest('.split')||part; var files=scope.querySelectorAll('.file'), panel=null;
    files.forEach(function(p){var on=p.dataset.file===f;p.classList.toggle('on',on);if(on)panel=p});
    if(!panel) return;
    panel.classList.add('lit');
    panel.querySelectorAll('.ln.hit').forEach(function(l){l.classList.remove('hit')});
    var first=null;
    (ent.dataset.lines||'').split(',').forEach(function(n){
      var l=panel.querySelector('.ln[data-n="'+n+'"]'); if(l){l.classList.add('hit'); if(!first) first=l;}
    });
    if(first){var pre=panel.querySelector('pre'); var y=first.offsetTop-pre.offsetTop-pre.clientHeight*0.3; pre.scrollTo({top:Math.max(0,y),behavior:'smooth'});}
  }
  document.querySelectorAll('aside.code').forEach(function(a){var f=a.querySelector('.file'); if(f) f.classList.add('on')});
  var ents=[].slice.call(document.querySelectorAll('.ent[data-file]'));
  ents.forEach(function(e){e.addEventListener('click',function(){activate(e)})});
  var ticking=false;
  function onScroll(){
    if(ticking) return; ticking=true;
    requestAnimationFrame(function(){
      ticking=false;
      var mid=window.innerHeight*0.38, best=null, bestD=1e9;
      for(var i=0;i<ents.length;i++){
        var r=ents[i].getBoundingClientRect();
        if(r.bottom<0||r.top>window.innerHeight||r.width===0) continue;
        var d=Math.abs((r.top+r.bottom)/2-mid);
        if(d<bestD){bestD=d;best=ents[i]}
      }
      if(best&&!best.classList.contains('on')) activate(best);
    });
  }
  window.addEventListener('scroll',onScroll,{passive:true});
  onScroll();
})();
"""

if __name__ == "__main__":
    lt = long_tab() if "nolong" not in sys.argv else None
    print(build(medium_html="auto", long_html=lt))
    print(build(medium_html="auto", long_html=lt, out_name="github.html", pdfs=("short", "medium", "long") if lt else ("short", "medium")))
