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

# ---------------------------------------------------------------- PDF
def deep_pdf(p, secs):
    o = []
    for sec in secs:
        o.append(f'<div class="deep"><div class="dlead"><div class="kick dk">Part {p["n"]:02d} · deeper</div><h3 class="dh">{md(sec["title"])}</h3>')
        blocks = sec["blocks"]; n = 0; first = True; prog = None
        while n < len(blocks):
            b = blocks[n]
            if b[0] == "p":
                grp = []
                while n < len(blocks) and blocks[n][0] == "p":
                    grp.append(blocks[n][1]); n += 1
                o.append('<div class="explain">' + "".join(f"<p>{md(t)}</p>" for t in grp) + '</div>')
            elif b[0] == "prog":
                prog = f"long/{b[1]}.cpp"
                o.append(M.listing(prog))
                if "nocompile" in b[2]:
                    o.append('<p class="fine nc">Not compiled here: it needs the library and its tools. Checked against the library\'s own documentation, listed in the sources.</p>')
                out = out_of(b[1])
                if out:
                    o.append(f'<h4 class="outh">What it printed</h4><pre class="term">{html.escape(out)}</pre>')
                n += 1
            elif b[0] == "note":
                grp = []
                while n < len(blocks) and blocks[n][0] == "note":
                    _, tags, kind, text = blocks[n]
                    code, idx = note_bits(prog, tags)
                    kc, kl = KIND.get(kind, ("", ""))
                    pill = f'<span class="pill {kc}">{kl}</span>' if kl else ""
                    grp.append(f'<div class="note {kc}">{pill}<p>{md(text)}</p><div class="ref">{M.line_ref(idx)}</div><pre class="use">{code}</pre></div>')
                    n += 1
                o.append('<div class="notes">' + "".join(grp) + '</div>')
            elif b[0] == "report":
                o.append(f'<h4 class="outh">{html.escape(b[1])}</h4><pre class="term rep">{html.escape(b[2])}</pre>'); n += 1
            elif b[0] == "watch":
                o.append('<div class="watch"><h4>Watch for</h4><ul>' + "".join(f"<li>{md(t)}</li>" for t in b[1]) + '</ul></div>'); n += 1
            elif b[0] == "card":
                grp = []
                while n < len(blocks) and blocks[n][0] == "card":
                    grp.append(f'<div class="dom{" you" if blocks[n][1] in ("you", "giants") else ""}"><h4>{CARD[blocks[n][1]]}</h4><p>{md(blocks[n][2])}</p></div>'); n += 1
                o.append(f'<div class="{"three" if len(grp) == 3 else "two" if len(grp) == 2 else "one"}">' + "".join(grp) + '</div>')
            if first:
                o.append('</div>'); first = False
        o.append('</div>')
    return "".join(o)

def part_pdf(p, secs):
    base = M.part_html(p)
    i = base.rindex('<div class="three">')
    return base[:i] + deep_pdf(p, secs) + '<h3 class="closing">Where it is used</h3>' + base[i:]

def lib_pdf(secs):
    p = LIB
    return (f'<section class="part mpart" id="libraries"><header><div class="kick">Part 23</div><h2>{html.escape(p["title"])}</h2></header>'
            + deep_pdf(p, secs).replace("· deeper", "· libraries") + '</section>')

EXTRA = """
section.mpart { break-before: page; margin-top: 0; }
.deep { margin-top: 16pt; border-top: 1px solid #2a2a35; padding-top: 9pt; }
.dlead { break-inside: avoid; }
.dk { color: #9a9aa8; font-size: 6.6pt; }
h3.dh { font-size: 15pt; margin: 3pt 0 7pt; letter-spacing: -.015em; }
h3.closing { margin-top: 18pt; }
.one { margin-top: 7pt; }
p.nc { margin: 0 0 8pt; }
pre.rep { border-left-color: #ff5a4d; color: #f0d2cc; }
"""

def build_pdf(parts):
    front = S.front("the long one",
        "The whole language at full depth. Each part: the idea in English, a real program and what it printed, every line taken apart, then the subtleties one at a time, each with its own tested program. Libraries come last.",
        "English first. Then a whole program, numbered, and what it printed. Then a note for each construct with its lines. Then the deeper sections, each built the same way.",
        parts=PARTS + [LIB], heading="Twenty-three parts, each built on the ones before")
    body = "".join(part_pdf(p, parts.get(p["key"], [])) for p in PARTS)
    if "libraries" in parts:
        body += lib_pdf(parts["libraries"])
    doc = f'<!DOCTYPE html><html lang="en-GB"><head><meta charset="utf-8"><title>C++, read</title><style>{S.CSS}{M.EXTRA}{EXTRA}</style></head><body>{front}{body}{M.sources()}</body></html>'
    out = ROOT / "out"
    (out / "cpp-read-long.html").write_text(doc)
    return render_pdf(out / "cpp-read-long.html", out / "cpp-read-long.pdf", "C++, read · the long one")

if __name__ == "__main__":
    parts = parse()
    bad = make_programs(parts)
    for name, err in bad:
        print("PROBLEM", name, "\n", err)
    print({k: len(v) for k, v in parts.items()})
    if "check" in sys.argv:
        for k, secs in parts.items():
            for sec in secs:
                prog = None
                for b in sec["blocks"]:
                    if b[0] == "prog": prog = f"long/{b[1]}.cpp"
                    if b[0] == "note":
                        try: note_bits(prog, b[1])
                        except Exception as e: print("TAG PROBLEM", k, sec["title"], e)
        sys.exit()
    if not bad:
        print("pages", build_pdf(parts))
