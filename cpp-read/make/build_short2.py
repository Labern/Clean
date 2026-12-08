#!/usr/bin/env python3
"""C++, read: the short guide, rewritten 8 Dec 2026. One source, two outputs.

    python3 build_short2.py check     compile and run every program, run the checks, write nothing else
    python3 build_short2.py           the same, then write the PDF, the Short tab of index.html and the artifact page

The words live in short2/*.txt, read in file-name order. Markup, line based:

    === key | Title                 a part
    @keys word word                 words the page's search finds this part by
    @lede                           then its paragraph: the part in two or three sentences
    @src key key                    keys from short2/sources.tsv that back the part
    ## Heading                      a heading inside the part
    text                            paragraphs, blank line between. `code`, **bold**, *italic*
    @prog name [opts] ... @end      a whole program. A line ending //#tag (or //#a,b) is one a note points at.
                                    opts: threads, norun, nocompile, fragment,
                                          dir=folder as=file.hpp   a file of a several-file program
                                          link=a.cpp,b.cpp          compile this file together with those
    @note tag+tag :: form           then its paragraph: a note about those lines. form is optional, \\n breaks it
    @table Left || Right ... @end   rows written  left || right
    @watch                          then "- item" lines
    @cards oldkey                   take the five where-it-is-used notes of that part of the first edition
    @card kind                      then its paragraph (tesla, plane, engine, you, giants): add or replace one
    @fine                           then its paragraph, small print

The look is the OrderBook look the long guide uses: white on black, DM Sans, a white rule under each heading,
colour only in code. Code is set in a face with no ligatures, so != is shown as the two characters it is.
"""
import base64, html, pathlib, re, shutil, subprocess, sys
from pygments import highlight
from pygments.lexers import CppLexer
from pygments.formatters import HtmlFormatter

HERE = pathlib.Path(__file__).resolve().parent
GUIDE = HERE.parent
TXT = HERE / "short2"
CODE = GUIDE / "code" / "short"
WORK = pathlib.Path("/tmp/cpp-read-short")
RUN, OUT = WORK / "run", WORK / "out"
LIVE = "https://labern.github.io/Clean/cpp-read/"
TAG = re.compile(r"\s*//#([a-z0-9,]+)\s*$")
CARDNAME = [("tesla", "In a Tesla"), ("plane", "In a plane"), ("engine", "In a game engine"),
            ("you", "Where you would use it"), ("giants", "Why the giants use it")]
LOGO = re.sub(r'width="[\d.]+" height="[\d.]+"', "", (HERE / "logo.svg").read_text(), count=1)
PROBLEMS, CHECKS = [], []

sys.path.insert(0, str(HERE))
from card_a import PARTS_A
from card_b import PARTS_B
from card_c import PARTS_C, WHY
OLD = {p["key"]: p for p in PARTS_A + PARTS_B + PARTS_C}


# ------------------------------------------------------------------ reading the words
def parse():
    parts, cur = [], None
    for f in sorted(TXT.glob("*.txt")):
        lines = f.read_text().split("\n")
        i = 0

        def para(i):
            buf = []
            while i < len(lines) and lines[i].strip() and not lines[i].startswith(("@", "## ", "=== ")):
                buf.append(lines[i].strip()); i += 1
            return " ".join(buf), i

        def until_end(i):
            buf = []
            while lines[i].rstrip() != "@end":
                buf.append(lines[i]); i += 1
            return buf, i + 1

        while i < len(lines):
            l = lines[i]
            if l.startswith("=== "):
                key, title = [x.strip() for x in l[4:].split("|")]
                cur = {"key": key, "title": title, "keys": "", "lede": "", "src": [], "blocks": [], "cards": {}, "watch": []}
                parts.append(cur); i += 1
            elif l.startswith("@keys "):
                cur["keys"] = l[6:].strip(); i += 1
            elif l.startswith("@lede"):
                cur["lede"], i = para(i + 1)
            elif l.startswith("@src "):
                cur["src"] = l.split()[1:]; i += 1
            elif l.startswith("## "):
                cur["blocks"].append(("h", l[3:].strip())); i += 1
            elif l.startswith("@prog "):
                w = l.split()
                code, i = until_end(i + 1)
                cur["blocks"].append(("prog", {"name": w[1], "opts": w[2:], "code": "\n".join(code).strip("\n")}))
            elif l.startswith("@stdin"):
                typed, i = until_end(i + 1)
                cur["blocks"][-1][1]["stdin"] = "\n".join(typed) + "\n"
            elif l.startswith("@note "):
                tags, _, form = l[6:].partition("::")
                text, i = para(i + 1)
                if not text:
                    PROBLEMS.append(f"{cur['key']}: note {tags} has no text")
                cur["blocks"].append(("note", tags.strip(), form.strip().replace("\\n", "\n"), text))
            elif l.startswith("@table"):
                head = l[6:].strip()
                rows, i = until_end(i + 1)
                rows = [tuple(c.strip() for c in r.split("||")) for r in rows if r.strip()]
                cur["blocks"].append(("table", tuple(c.strip() for c in head.split("||")) if head else None, rows))
            elif l.startswith("@watch"):
                i += 1
                while i < len(lines) and lines[i].startswith("- "):
                    cur["watch"].append(lines[i][2:].strip()); i += 1
            elif l.startswith("@cards "):
                old = OLD[l.split()[1]]
                for k, _ in CARDNAME:
                    cur["cards"][k] = old[k]
                i += 1
            elif l.startswith("@card "):
                kind = l.split()[1]
                cur["cards"][kind], i = para(i + 1)
            elif l.startswith("@fine"):
                text, i = para(i + 1)
                cur["blocks"].append(("fine", text))
            elif l.startswith("@"):
                PROBLEMS.append(f"{f.name}: unknown instruction {l}"); i += 1
            elif l.strip():
                text, i = para(i)
                cur["blocks"].append(("p", text))
            else:
                i += 1
    for n, p in enumerate(parts, 1):
        p["n"] = n
        KEYNUM[p["key"]] = n
        for kind, _ in CARDNAME:
            if kind not in p["cards"]:
                PROBLEMS.append(f"{p['key']}: no {kind} note")
        if not p["lede"] or not p["src"] or not p["watch"]:
            PROBLEMS.append(f"{p['key']}: lede, @src or @watch missing")
    return parts


def opt(pr, name):
    for o in pr["opts"]:
        if o.startswith(name + "="):
            return o[len(name) + 1:]
    return None


# ------------------------------------------------------------------ the programs
def prepare(parts):
    """Give every program its file, strip the tags, compile and run it."""
    if CODE.exists():
        shutil.rmtree(CODE)
    CODE.mkdir(parents=True)
    RUN.mkdir(parents=True, exist_ok=True)
    for p in parts:
        for b in p["blocks"]:
            if b[0] != "prog":
                continue
            pr = b[1]
            folder, fixed = opt(pr, "dir"), opt(pr, "as")
            rel = f"{p['n']:02d}_{folder}/{fixed}" if folder else f"{p['n']:02d}_{pr['name']}.cpp"
            pr["rel"] = "code/short/" + rel
            pr["path"] = CODE / rel
            pr["path"].parent.mkdir(parents=True, exist_ok=True)
            link = opt(pr, "link")
            flags = " -pthread" if "threads" in pr["opts"] else ""
            nocompile = any(o in pr["opts"] for o in ("nocompile", "fragment"))
            pr["nocompile"] = nocompile
            exe = pr["path"].stem if not folder else pr["name"]
            files = pr["path"].name + ((" " + link.replace(",", " ")) if link else "")
            head = [] if nocompile else [f"// Build:  clang++ -std=c++20{flags} {files} -o {exe}"]
            raw = head + pr["code"].split("\n")
            clean, tags = [], {}
            for n, line in enumerate(raw):
                m = TAG.search(line)
                if m:
                    for t in m.group(1).split(","):
                        tags.setdefault(t, []).append(n)
                    line = line[:m.start()]
                clean.append(line.rstrip())
            pr["lines"], pr["tags"] = clean, tags
            pr["path"].write_text("\n".join(clean) + "\n")
            pr["out"] = ""
            if "fragment" not in pr["opts"]:
                lint(p, pr)
    for p in parts:
        for b in p["blocks"]:
            if b[0] != "prog" or b[1]["nocompile"]:
                continue
            pr = b[1]
            srcs = [pr["path"].name] + (opt(pr, "link") or "").split(",")
            srcs = [s for s in srcs if s]
            exe = RUN / (pr["path"].parent.name + "_" + pr["path"].stem)
            extra = ["-pthread"] if "threads" in pr["opts"] else []
            for compiler in ("clang++", "g++"):
                target = str(exe) if compiler == "clang++" else str(exe) + "_gxx"
                r = subprocess.run([compiler, "-std=c++20", "-Wall", "-Wextra"] + extra + srcs + ["-o", target],
                                   capture_output=True, text=True, cwd=str(pr["path"].parent))
                if r.returncode != 0:
                    PROBLEMS.append(f"{pr['rel']} does not compile with {compiler}:\n{r.stderr[:1800]}")
                elif r.stderr.strip():
                    (PROBLEMS if compiler == "clang++" else CHECKS).append(f"{pr['rel']} warns with {compiler}:\n{r.stderr[:1200]}")
            if "norun" in pr["opts"] or not exe.exists():
                continue
            try:
                x = subprocess.run([str(exe)], capture_output=True, text=True, timeout=10, cwd=str(RUN), input=pr.get("stdin", ""))
                pr["out"] = x.stdout.rstrip("\n")
                if x.returncode != 0 or x.stderr.strip():
                    PROBLEMS.append(f"{pr['rel']} exit {x.returncode}: {x.stderr[:400]}")
            except subprocess.TimeoutExpired:
                PROBLEMS.append(f"{pr['rel']} did not finish")


def lint(p, pr):
    """His code rules, as far as a script can test them."""
    name = pr["rel"]
    includes = []
    for n, line in enumerate(pr["lines"], 1):
        s = line.strip()
        code = re.sub(r'"(\\.|[^"\\])*"', '""', s)
        code = re.sub(r"'(\\.|[^'\\])*'", "''", code)
        bare = code.split("//")[0].rstrip()
        if "using namespace" in bare:
            PROBLEMS.append(f"{name}:{n} using namespace")
        if bare.endswith("{") and bare != "{":
            PROBLEMS.append(f"{name}:{n} opening brace not on its own line: {s}")
        if re.search(r"\?[^:]*:", bare) and "::" not in bare.split("?")[1][:3]:
            CHECKS.append(f"{name}:{n} is this a ternary? {s}")
        if len(line) > 96:
            CHECKS.append(f"{name}:{n} is {len(line)} characters wide")
        m = re.search(r"//\s*(\S)", code)
        if m and m.group(1).islower() and not re.search(r"//\s*(std::|track::|[a-z_A-Z]+\.hpp)", code):
            PROBLEMS.append(f"{name}:{n} comment does not start with a capital: {s}")
        if s.startswith("#include"):
            includes.append(re.sub(r'[<>"]', "", s.split()[1]).lower())
            if "//" not in s:
                PROBLEMS.append(f"{name}:{n} include without a comment saying what it provides")
        if re.search(r"\bnew\s+\w+\[", bare) or re.search(r"\bdelete\[", bare):
            PROBLEMS.append(f"{name}:{n} write new T [n] and delete [] with the space")
    if includes != sorted(includes):
        PROBLEMS.append(f"{name} includes are not in alphabetical order: {includes}")


def groups(p):
    """Blocks of a part, with each run of programs and their notes gathered into one group."""
    out, blocks, i = [], p["blocks"], 0
    while i < len(blocks):
        b = blocks[i]
        if b[0] == "prog":
            progs, notes = [], []
            while i < len(blocks) and blocks[i][0] in ("prog", "note"):
                if blocks[i][0] == "prog":
                    if notes:
                        break
                    progs.append(blocks[i][1])
                else:
                    notes.append(blocks[i])
                i += 1
            resolved = []
            for _, tagspec, form, text in notes:
                want = tagspec.split("+")
                home = next((pr for pr in progs if all(t in pr["tags"] for t in want)), None)
                if not home:
                    PROBLEMS.append(f"{p['key']}: no program in the group has tags {tagspec}")
                    continue
                idx = sorted(n for t in want for n in home["tags"][t])
                resolved.append((home, idx, form, text))
            for pr in progs:
                used = {t for _, tagspec, _, _ in notes for t in tagspec.split("+")}
                for t in pr["tags"]:
                    if t not in used:
                        CHECKS.append(f"{pr['rel']}: tag {t} has no note")
            out.append(("group", progs, resolved))
        else:
            out.append(b); i += 1
    return out


# ------------------------------------------------------------------ small pieces
def hl(code):
    return highlight(code, CppLexer(), HtmlFormatter(nowrap=True)).rstrip("\n")


KEYNUM = {}


def md(text):
    codes = []
    text = re.sub(r"\[\[([a-z]+)\]\]", lambda m: str(KEYNUM[m.group(1)]) if m.group(1) in KEYNUM else m.group(0), text)

    def stash(m):
        codes.append(f"<code>{html.escape(m.group(1))}</code>")
        return f"\x00{len(codes) - 1}\x00"
    t = re.sub(r"`([^`]+)`", stash, text)
    t = html.escape(t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    t = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<i>\1</i>", t)
    return re.sub(r"\x00(\d+)\x00", lambda m: codes[int(m.group(1))], t)


def dedent(ls):
    pad = min((len(l) - len(l.lstrip()) for l in ls if l.strip()), default=0)
    return [l[pad:] for l in ls]


def line_ref(idx):
    runs, start, prev = [], idx[0], idx[0]
    for n in idx[1:] + [None]:
        if n is None or n != prev + 1:
            runs.append((start, prev)); start = n
        prev = n
    words = [f"{a + 1}" if a == b else f"{a + 1} to {b + 1}" for a, b in runs]
    return ("Line " if len(idx) == 1 else "Lines ") + ", ".join(words)


def picked(pr, idx):
    return hl("\n".join(dedent([pr["lines"][n] for n in idx])))


def sources():
    rows = {}
    for l in (TXT / "sources.tsv").read_text().strip().split("\n"):
        k, title, url = l.split("\t")
        rows[k] = (title, url)
    return rows


def src_numbers(p, SRC):
    order = list(SRC)
    for k in p["src"]:
        if k not in SRC:
            PROBLEMS.append(f"{p['key']}: source {k} is not in sources.tsv")
    return ", ".join(str(order.index(k) + 1) for k in p["src"] if k in SRC)


def counts(parts):
    progs = [b[1] for p in parts for b in p["blocks"] if b[0] == "prog"]
    return len([pr for pr in progs if not pr["nocompile"]]), sum(len(pr["lines"]) for pr in progs)


# ------------------------------------------------------------------ the web page: the Short tab
def file_html(pr, cls=""):
    marked = hl("\n".join(pr["lines"])).split("\n")
    body = "".join(f'<span class="ln" data-n="{n}"><i>{n + 1}</i>{h or " "}</span>' for n, h in enumerate(marked))
    return (f'<div class="file{cls}" data-file="{pr["rel"]}"><div class="fname"><a href="{pr["rel"]}">{pr["rel"]}</a></div>'
            f'<pre>{body}</pre></div>')


def group_html(progs, notes):
    last = next((pr for pr in reversed(progs) if pr["out"]), None)
    said = f'<h4 class="outh">What it printed</h4><pre class="term">{html.escape(last["out"])}</pre>' if last else ""
    if last and last.get("stdin"):
        said = f'<h4 class="outh">What was typed in</h4><pre class="term">{html.escape(last["stdin"].rstrip())}</pre>' + said
    fine = "".join('<p class="fine">A fragment. It is not a whole program and was not compiled here.</p>' for pr in progs if "fragment" in pr["opts"])
    if not notes:
        return "".join(file_html(pr, " solo on") for pr in progs) + fine + said
    ents = []
    for home, idx, form, text in notes:
        where = (home["path"].name + ", " if len(progs) > 1 else "") + line_ref(idx)
        see = ""
        if form:
            see = '<div class="see"><code>' + "<br>".join(html.escape(l).replace("  ", "&nbsp; ") for l in form.split("\n")) + "</code></div>"
        ents.append(f'<div class="ent" data-file="{home["rel"]}" data-lines="{",".join(map(str, idx))}"><div class="ref">{where}</div>{see}'
                    f'<p>{md(text)}</p><pre class="use">{picked(home, idx)}</pre></div>')
    return (f'<div class="split"><div class="ents">{"".join(ents)}</div><aside class="code">{"".join(file_html(pr) for pr in progs)}</aside></div>'
            + fine + said)


def table_html(head, rows):
    o = ['<div class="reading">']
    if head:
        o.append("<div class=\"rh\">" + "".join(f"<p>{md(c)}</p>" for c in head) + "</div>")
    o += ["<div>" + "".join(f"<p>{md(c)}</p>" for c in r) + "</div>" for r in rows]
    return "".join(o) + "</div>"


def cards_html(p):
    c = p["cards"]
    three = "".join(f'<div class="dom"><h4>{t}</h4><p>{md(c[k])}</p></div>' for k, t in CARDNAME[:3])
    two = "".join(f'<div class="dom you"><h4>{t}</h4><p>{md(c[k])}</p></div>' for k, t in CARDNAME[3:])
    return f'<h3>Where it is used</h3><div class="cards three">{three}</div><div class="cards two">{two}</div>'


def part_html(p, SRC):
    o = [f'<section class="part" id="s-{p["key"]}" data-keys="{html.escape(p["keys"])}"><header><h2 data-n="{p["n"]:02d}">{html.escape(p["title"])}</h2>'
         f'<p class="gist">{md(p["lede"])}</p></header>']
    run = []

    def flush():
        if run:
            o.append('<div class="explain">' + "".join(run) + "</div>"); run.clear()
    for b in groups(p):
        if b[0] == "p":
            run.append(f"<p>{md(b[1])}</p>"); continue
        flush()
        if b[0] == "h":
            o.append(f"<h3>{md(b[1])}</h3>")
        elif b[0] == "group":
            o.append(group_html(b[1], b[2]))
        elif b[0] == "table":
            o.append(table_html(b[1], b[2]))
        elif b[0] == "fine":
            o.append(f'<p class="fine">{md(b[1])}</p>')
    flush()
    o.append('<div class="watch"><h4>Watch for</h4><ul>' + "".join(f"<li>{md(t)}</li>" for t in p["watch"]) + "</ul></div>")
    o.append(cards_html(p))
    o.append(f'<p class="fine srcline">Sources: {src_numbers(p, SRC)}. The list is at the end.</p></section>')
    return "".join(o)


def tab_html(parts, SRC):
    nprog, nlines = counts(parts)
    toc = "".join(f'<a href="#s-{p["key"]}" data-jump="{p["key"]}"><span>{p["n"]:02d}</span>{html.escape(p["title"])}</a>' for p in parts)
    why = "".join(f"<div><b>{html.escape(a)}</b><span>{html.escape(b)}</span></div>" for a, b in WHY["reasons"])
    facts = "".join(f'<div class="dom"><h4>{a}</h4><p>{md(b)}</p><p class="src">{html.escape(c)}</p></div>' for a, b, c in WHY["facts"])
    srcs = "".join(f'<li>{n}. {html.escape(t)}<br><a href="{u}">{html.escape(u)}</a></li>' for n, (t, u) in enumerate(SRC.values(), 1))
    cover = f'''<section class="cover"><h1>C++<span class="plain">, read</span></h1>
<p class="sub">The language from the first line to the standard library, written to be read. Each part says the idea in English, then shows one whole program about your cats, your cars, your lap times or your exchange, then takes that program apart line by line.</p>
<div class="explain"><p><b>How the page works.</b> The English comes first and stands on its own. Beside each set of notes is the program they describe. As you scroll, the note you are on lights its lines in the program. On a phone the program comes first, whole, and each note repeats its own lines.</p>
<p><b>What was checked.</b> All {nprog} programs were compiled with two compilers, with warnings on, and run. Every "What it printed" box is what the program printed. Where a rule of the language is stated as a fact, a program on the page shows it happening.</p>
<p><b>The order.</b> {md((TXT / "order.txt").read_text().strip())}</p></div>
<h3>The parts</h3><div class="toc2">{toc}</div>
<h3>Why C++</h3><div class="why">{why}</div><div class="cards three">{facts}</div></section>'''
    tail = (f'<section class="part" id="s-sources"><header><h2 data-n="">Sources</h2></header><ul class="srcs">{srcs}</ul>'
            '<p class="fine">Programs were compiled with clang++ 18 and g++ 13 as C++20, with -Wall -Wextra and no warnings from clang++. '
            'The Tesla, plane and engine notes describe how software of that kind uses each idea. Where a published rule exists it is named and its source is in this list. '
            'No company code is shown.</p></section>')
    return cover + "".join(part_html(p, SRC) for p in parts) + tail


TAB_CSS = """
code,pre,.fname{font-variant-ligatures:none;font-feature-settings:"liga" 0,"calt" 0}
#tab-short .cover{padding:8vh 0 2vh}
#tab-short h1 .plain{font-weight:300;color:#8E8E8E}
#tab-short .ent{cursor:pointer}
#tab-short .ent .ref{font:400 calc(11px*var(--s)) Menlo,Monaco,"SF Mono","DejaVu Sans Mono",monospace;color:#8E8E8E;margin-bottom:calc(7px*var(--s))}
#tab-short .ent p{font-size:calc(15.5px*var(--s));line-height:1.56}
#tab-short .ent .see code{color:#fff}
#tab-short .file.lit .ln{opacity:.55}
#tab-short .toc2{columns:2;column-gap:calc(36px*var(--s));max-width:calc(1080px*var(--s));margin:calc(10px*var(--s)) 0 calc(26px*var(--s))}
#tab-short .toc2 a{display:flex;gap:calc(14px*var(--s));padding:calc(9px*var(--s)) 0;border-bottom:calc(1px*var(--s)) solid #2A2A2A;color:#fff;text-decoration:none;break-inside:avoid}
#tab-short .toc2 span{font:500 calc(12px*var(--s)) Menlo,Monaco,"DejaVu Sans Mono",monospace;color:#8E8E8E;padding-top:calc(3px*var(--s))}
#tab-short .why b{color:#fff;font-weight:600}#tab-short .why span{color:#D0D1D2}#tab-short .why div{border-top-color:#2A2A2A}
#tab-short .reading{margin:calc(6px*var(--s)) 0 calc(22px*var(--s));border-bottom:calc(1px*var(--s)) solid #2A2A2A}
#tab-short .reading div{border-top-color:#2A2A2A}#tab-short .reading .rh{border-top-color:#fff}
#tab-short .reading .rh p{color:#8E8E8E;font-size:calc(12px*var(--s));font-weight:600;letter-spacing:.07em;text-transform:uppercase}
#tab-short .reading p{color:#D0D1D2;line-height:1.55}
#tab-short h4.outh{margin-top:calc(18px*var(--s))}
#tab-short .srcline{margin-top:calc(18px*var(--s))}
#tab-short ul.srcs li{border-top-color:#2A2A2A;color:#D0D1D2}
#tab-short .split{margin-bottom:calc(10px*var(--s))}
html.narrow #tab-short .split{display:flex;flex-direction:column}
html.narrow #tab-short aside.code{display:flex;position:static;max-height:none;order:-1;margin-bottom:calc(16px*var(--s));gap:calc(10px*var(--s))}
html.narrow #tab-short aside.code .file{display:flex}
html.narrow #tab-short .file .ln{opacity:1}
html.narrow #tab-short .toc2{columns:1}
"""

LIST_JS = """function listParts(){ if(!res) return; var tab=document.querySelector('.tab.on'); if(!tab) return; res.innerHTML='';
    tab.querySelectorAll('section.part').forEach(function(sec){ var h=sec.querySelector('h2'); if(!h||!h.dataset.n) return;
      var a=document.createElement('a'); a.href='#'+sec.id; var s=document.createElement('span'); s.textContent=h.dataset.n; a.appendChild(s);
      a.appendChild(document.createTextNode(h.textContent)); a.onclick=function(ev){ev.preventDefault(); go(sec,false)}; res.appendChild(a); }); }
  listParts();
"""


def once(text, old, new):
    if text.count(old) != 1:
        raise SystemExit(f"expected exactly one of: {old[:70]}")
    return text.replace(old, new)


def assemble(parts, SRC):
    page = (GUIDE / "index.html").read_text()
    a, b = page.index('<div class="tab on" id="tab-short">'), page.index('<div class="tab" id="tab-medium">')
    page = page[:a] + '<div class="tab on" id="tab-short">\n' + tab_html(parts, SRC) + "\n</div>\n" + page[b:]
    page = re.sub(r"/\*short2\*/.*?/\*end short2\*/", "", page, flags=re.S)
    style_end = page.index("</style>")
    long_rules = re.findall(r"#tab-long[^{}]*\{[^{}]*\}", page[:style_end])
    clone = "\n".join(r.replace("#tab-long", "#tab-short") for r in long_rules)
    page = page[:style_end] + "/*short2*/" + clone + TAB_CSS + "/*end short2*/" + page[style_end:]
    if "function listParts" not in page:
        page = once(page, "if(!words.length){res.innerHTML=partsHTML; bindJumps(); hits=[]; return}", "if(!words.length){listParts(); hits=[]; return}")
        page = once(page, "  function esc(t){", "  " + LIST_JS + "  function esc(t){")
        page = once(page, "try{localStorage.setItem('cppread-tab',name)}catch(e){}", "try{localStorage.setItem('cppread-tab',name)}catch(e){}\n    if(typeof q!=='undefined'&&q&&!q.value) listParts();")
    for bad in "≠≤≥→⇒":
        inside = page[page.index('id="tab-short"'):page.index('id="tab-medium"')]
        if bad in inside:
            raise SystemExit(f"the Short tab contains the character {bad}")
    (GUIDE / "index.html").write_text(page)
    art = page.replace('href="code/', f'href="{LIVE}code/').replace("pl.href='cpp-read-'", f"pl.href='{LIVE}cpp-read-'")
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "artifact.html").write_text(art)
    return len(page)


# ------------------------------------------------------------------ the PDF, in the long guide's look
def pdf_css():
    src = (HERE / "build_long.py").read_text()
    css = re.search(r'CSS = FONTFACE \+ GH \+ """(.*?)"""', src, re.S).group(1)
    gh = HtmlFormatter(style="github-dark").get_style_defs(".gh")
    gh = "\n".join(l for l in gh.split("\n") if l.startswith(".gh ") and not l.startswith(".gh {")).replace("font-style: italic", "font-style: normal")
    font = base64.b64encode((HERE / "fonts" / "DMSans.woff2").read_bytes()).decode()
    face = '@font-face{font-family:"DM Sans";font-weight:100 1000;src:url(data:font/woff2;base64,' + font + ') format("woff2")}'
    extra = """
pre.code.keep { break-inside: avoid; }
.usedin { break-inside: avoid; }
td.l { width: 47%; } td.h p { color: #8E8E8E; font-size: 7.4pt; font-weight: 600; letter-spacing: .07em; text-transform: uppercase; }
table.plain td.l { width: 40%; } table.plain td.l p { font-size: 9.6pt; line-height: 1.5; }
.srcline { margin-top: 10pt; break-before: avoid; }
h3 { margin-top: 16pt; }
"""
    return face + gh + css + extra


def listing_pdf(pr):
    marked = hl("\n".join(pr["lines"])).split("\n")
    body = "".join(f'<span class="ln"><i>{n + 1}</i>{h or " "}</span>' for n, h in enumerate(marked))
    keep = " keep" if len(marked) <= 60 else ""
    return f'<div class="fname">{pr["rel"]}</div><pre class="code gh{keep}">{body}</pre>'


def part_pdf(p, SRC):
    o = [f'<section id="{p["key"]}"><h2 data-n="{p["n"]:02d}">{html.escape(p["title"])}</h2><p class="lede">{md(p["lede"])}</p>']
    for b in groups(p):
        if b[0] == "p":
            o.append(f"<p>{md(b[1])}</p>")
        elif b[0] == "h":
            o.append(f"<h3>{md(b[1])}</h3>")
        elif b[0] == "fine":
            o.append(f'<p class="fine">{md(b[1])}</p>')
        elif b[0] == "table":
            rows = []
            if b[1]:
                rows.append("<tr>" + "".join(f'<td class="{"l" if n == 0 else "r"} h"><p>{md(c)}</p></td>' for n, c in enumerate(b[1])) + "</tr>")
            rows += ["<tr>" + "".join(f'<td class="{"l" if n == 0 else "r"}"><p>{md(c)}</p></td>' for n, c in enumerate(r)) + "</tr>" for r in b[2]]
            o.append('<table class="plain">' + "".join(rows) + "</table>")
        elif b[0] == "group":
            progs, notes = b[1], b[2]
            o += [listing_pdf(pr) for pr in progs]
            o += ['<p class="fine">A fragment. It is not a whole program and was not compiled here.</p>' for pr in progs if "fragment" in pr["opts"]]
            last = next((pr for pr in reversed(progs) if pr["out"]), None)
            if last and last.get("stdin"):
                o.append(f'<h5>What was typed in</h5><pre class="said">{html.escape(last["stdin"].rstrip())}</pre>')
            if last:
                o.append(f'<h5>What it printed</h5><pre class="said">{html.escape(last["out"])}</pre>')
            if notes:
                rows = []
                for home, idx, form, text in notes:
                    where = (home["path"].name + ", " if len(progs) > 1 else "") + line_ref(idx)
                    rows.append(f'<tr><td class="l"><div class="ref">{where}</div><pre class="gh">{picked(home, idx)}</pre></td><td class="r"><p>{md(text)}</p></td></tr>')
                o.append("<h5>Line by line</h5><table>" + "".join(rows) + "</table>")
    o.append("<h5>Watch for</h5><ul>" + "".join(f"<li>{md(t)}</li>" for t in p["watch"]) + "</ul>")
    c = p["cards"]
    o.append('<div class="usedin"><h3>Where it is used</h3><div class="cols c3">' + "".join(f'<div class="card"><h5>{t}</h5><p>{md(c[k])}</p></div>' for k, t in CARDNAME[:3]) + "</div>")
    o.append('<div class="cols c2">' + "".join(f'<div class="card"><h5>{t}</h5><p>{md(c[k])}</p></div>' for k, t in CARDNAME[3:]) + "</div>")
    o.append(f'<p class="fine srcline">Sources: {src_numbers(p, SRC)}</p></div></section>')
    return "".join(o)


def build_pdf(parts, SRC):
    from playwright.sync_api import sync_playwright
    from pypdf import PdfReader, PdfWriter
    from reportlab.pdfgen import canvas
    from reportlab.lib.pagesizes import A4
    from reportlab.lib.colors import HexColor
    nprog, nlines = counts(parts)
    front = f"""
<section class="cover"><div class="logo">{LOGO}</div><h1>C++<span>, read</span></h1>
<p class="lede">The short guide. The language from the first line to the standard library, written to be read: English first, then one whole program, then every line of it taken apart.</p>
<div class="stats"><div><b>{len(parts)}</b><span>parts, each built on the ones before</span></div><div><b>{nprog}</b><span>programs, every one compiled and run</span></div>
<div><b>{nlines:,}</b><span>lines of code, all shown in full</span></div><div><b>3</b><span>places each idea is followed into: a Tesla, a plane, a game engine</span></div></div></section>
<section><h2 data-n="00">What this is</h2>
<p class="lede">A guide for reading C++. The English stands on its own. The programs show the same thing happening.</p>
<table><tr><td class="n">1</td><td class="r"><p><b>The idea, in English.</b> Every word a program uses is explained before the program appears.</p></td></tr>
<tr><td class="n">2</td><td class="r"><p><b>One whole program</b>, numbered, about your cats, your cars, your lap times or your exchange, and what it printed when it was run.</p></td></tr>
<tr><td class="n">3</td><td class="r"><p><b>Line by line.</b> On the left, lines lifted from that program with their line numbers. On the right, what they are.</p></td></tr>
<tr><td class="n">4</td><td class="r"><p><b>Watch for.</b> The mistakes that part is known for.</p></td></tr>
<tr><td class="n">5</td><td class="r"><p><b>Where it is used.</b> In a Tesla, in a plane, in a game engine, in your own work, and in the largest codebases.</p></td></tr></table>
<p>{md((TXT / "order.txt").read_text().strip())}</p>
<p class="fine">All {nprog} programs were compiled with clang++ 18 and g++ 13 as C++20, with warnings on, and run. Every "What it printed" box is what the program printed. The Tesla, plane and engine notes describe how software of that kind uses each idea. Where a published rule exists it is named, and the source is listed at the end. No company code is shown.</p>
<h3>The parts</h3><div class="toc">{"".join(f'<div><span>{p["n"]:02d}</span>{html.escape(p["title"])}</div>' for p in parts)}</div>
</section>"""
    tail = ('<section><h2 data-n="">Sources</h2><table>' + "".join(f'<tr><td class="n">{n}</td><td class="r"><p>{html.escape(t)}<br><span class="mono fine">{html.escape(u)}</span></p></td></tr>'
            for n, (t, u) in enumerate(SRC.values(), 1)) + "</table></section>")
    doc = f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>C++, read</title><style>{pdf_css()}</style></head><body>{front}{"".join(part_pdf(p, SRC) for p in parts)}{tail}</body></html>'
    for bad in "≠≤≥→⇒":
        if bad in doc:
            raise SystemExit(f"the PDF text contains the character {bad}")
    OUT.mkdir(parents=True, exist_ok=True)
    hp, pdf = OUT / "cpp-read-short.html", OUT / "cpp-read-short.pdf"
    hp.write_text(doc)
    foot = '''<div style="width:100%;font-family:'DM Sans','DejaVu Sans',sans-serif;font-size:6.4pt;color:#6a6a6a;padding:0 13mm;display:flex;justify-content:space-between"><span>C++, read</span><span><span class="pageNumber"></span> / <span class="totalPages"></span></span></div>'''
    with sync_playwright() as pw:
        br = pw.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
        pg = br.new_page()
        pg.goto(f"file://{hp}")
        pg.wait_for_timeout(900)
        pg.pdf(path=str(pdf), format="A4", print_background=True, display_header_footer=True, header_template="<span></span>", footer_template=foot, prefer_css_page_size=True)
        br.close()
    bgp = WORK / "bgA4.pdf"
    c = canvas.Canvas(str(bgp), pagesize=A4); c.setFillColor(HexColor("#000000")); c.rect(0, 0, A4[0], A4[1], stroke=0, fill=1); c.save()
    r = PdfReader(str(pdf)); w = PdfWriter()
    for page in r.pages:
        bg = PdfReader(str(bgp)).pages[0]; bg.merge_page(page); w.add_page(bg)
    w.add_metadata({"/Title": "C++, read: the short guide", "/Author": "PARADOXICA Ltd."})
    w.write(str(pdf))
    small = str(pdf) + ".small"
    if shutil.which("qpdf") and subprocess.run(["qpdf", "--object-streams=generate", "--recompress-flate", "--compression-level=9", str(pdf), small]).returncode in (0, 3):
        shutil.move(small, str(pdf))
    shutil.copy(pdf, GUIDE / "cpp-read-short.pdf")
    return len(r.pages)


def prose_checks(parts):
    for p in parts:
        words = [p["lede"]] + p["watch"] + list(p["cards"].values())
        for b in p["blocks"]:
            if b[0] in ("p", "fine"):
                words.append(b[1])
            elif b[0] == "note":
                words.append(b[3])
            elif b[0] == "table":
                words += [c for r in b[2] for c in r]
        for t in words:
            plain = re.sub(r"`[^`]+`", "", t)
            for bad in ("—", "≠", "→", "PARADOX ", "RAII", " e.g.", " i.e."):
                if bad in plain and "× PARADOX" not in plain:
                    PROBLEMS.append(f"{p['key']}: '{bad}' in: {t[:80]}")
            for caps in re.findall(r"\b[A-Z]{2,}\b", plain):
                if caps not in ("AV", "MISRA", "LLVM", "JSF", "UE", "OK", "II", "ES", "STL", "SL", "AUTOSAR", "NAME", "NULL", "PARADOXICA"):
                    CHECKS.append(f"{p['key']}: capitals '{caps}' in: {t[:70]}")
        if p["title"].endswith("."):
            PROBLEMS.append(f"{p['key']}: full stop in the title")


if __name__ == "__main__":
    parts = parse()
    prepare(parts)
    SRC = sources()
    for p in parts:
        groups(p); src_numbers(p, SRC)
    prose_checks(parts)
    for c in dict.fromkeys(CHECKS):
        print("CHECK THIS", c)
    for c in dict.fromkeys(PROBLEMS):
        print("PROBLEM", c)
    nprog, nlines = counts(parts)
    print(len(parts), "parts,", nprog, "programs,", nlines, "lines of code")
    if PROBLEMS or "check" in sys.argv:
        sys.exit(1 if PROBLEMS else 0)
    print("page bytes", assemble(parts, SRC))
    print("pdf pages", build_pdf(parts, SRC))
