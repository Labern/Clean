"""Shared machinery: tagged source files, mini markup, highlighting, PDF rendering."""
import html, re, pathlib
from pygments import highlight
from pygments.lexers import CppLexer, BashLexer
from pygments.formatters import HtmlFormatter

ROOT = pathlib.Path("/home/claude/cpp")
SRC = ROOT / "src"
TAG = re.compile(r"\s*//#([a-z]+)\s*$")
LOGO = (ROOT / "logo.svg").read_text()
LOGO = re.sub(r'width="[\d.]+" height="[\d.]+"', '', LOGO, count=1)

_cache = {}
def load(name):
    """Return (clean_lines, tags) where tags maps tag -> list of 0-based line indexes."""
    if name in _cache:
        return _cache[name]
    lines, tags = [], {}
    for i, raw in enumerate((SRC / name).read_text().rstrip("\n").split("\n")):
        m = TAG.search(raw)
        if m:
            tags.setdefault(m.group(1), []).append(i)
            raw = raw[:m.start()]
        lines.append(raw.rstrip())
    _cache[name] = (lines, tags)
    return _cache[name]

def resolve(part_file, tag):
    """tag may be 'tag', 'a+b', or 'file:tag'. Returns (file, [line indexes])."""
    f = part_file
    if ":" in tag:
        f, tag = tag.split(":")
        if "/" not in f and "/" in part_file:
            f = part_file.rsplit("/", 1)[0] + "/" + f
    lines, tags = load(f)
    idx = []
    for t in tag.split("+"):
        if t not in tags:
            raise KeyError(f"{f}: no tag {t}")
        idx += tags[t]
    return f, sorted(idx)

def dedent(ls):
    pad = min((len(l) - len(l.lstrip()) for l in ls if l.strip()), default=0)
    return [l[pad:] for l in ls]

def hl(code, lexer=None):
    return highlight(code, lexer or CppLexer(), HtmlFormatter(nowrap=True)).rstrip("\n")

def hl_lines(code):
    return hl(code).split("\n")

def md(text):
    """`code`, **bold**, *italic*; everything else escaped. Bold may contain code."""
    codes = []
    def stash(m):
        codes.append(f"<code>{html.escape(m.group(1))}</code>")
        return f"\x00{len(codes)-1}\x00"
    t = re.sub(r"`([^`]+)`", stash, text)
    t = html.escape(t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    t = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<i>\1</i>", t)
    return re.sub(r"\x00(\d+)\x00", lambda m: codes[int(m.group(1))], t)

def use_code(part, row):
    """Return (html, file, line_indexes) for the 'in use' code of a row."""
    tag = row[2]
    alt = row[3] if len(row) > 3 else None
    if tag:
        f, idx = resolve(part["file"], tag)
        lines, _ = load(f)
        return hl("\n".join(dedent([lines[i] for i in idx]))), f, idx
    if alt:
        lexer = BashLexer() if alt.startswith("clang++") else None
        return hl(alt, lexer), None, []
    return None, None, []

PYG = """
.c1,.cm,.cp,.cpf{color:#6f7080}.cp,.cpf{color:#8d8ea0}
.k,.kr,.kd,.kn{color:#b9a5f5}.kt{color:#7fd6c2}.kc{color:#f2a36b}
.s,.sc,.s1,.s2,.se,.sa,.dl{color:#d9c38a}.mi,.mf,.mh,.mb,.il{color:#f2a36b}
.nf,.nc,.n,.nn,.nl{color:#eceaf2}.o,.p{color:#a9a9b8}.nb{color:#7fd6c2}
"""

PAGE_MM = (198, 140)   # the page Chrome lays out: A4 landscape divided by 1.5
ZOOM = 1.5             # every page is then enlarged by this, so the type is 150% and the layout is unchanged

def render_pdf(html_path, pdf_path, running_title):
    from playwright.sync_api import sync_playwright
    from pypdf import PdfReader, PdfWriter, Transformation
    from reportlab.pdfgen import canvas
    from reportlab.lib.colors import HexColor
    mm = 72 / 25.4
    big = (PAGE_MM[0] * ZOOM * mm, PAGE_MM[1] * ZOOM * mm)
    head = f'''<div style="width:100%;font-family:Inter,'DejaVu Sans',sans-serif;font-size:5.6pt;color:#7d7d8a;padding:0 9mm;display:flex;justify-content:space-between;letter-spacing:.14em;text-transform:uppercase"><span>{running_title}</span><span>★★★★★ × PARADOX™ &nbsp;Training guide</span></div>'''
    foot = '''<div style="width:100%;font-family:Inter,'DejaVu Sans',sans-serif;font-size:5.6pt;color:#7d7d8a;padding:0 9mm;text-align:right;letter-spacing:.1em"><span class="pageNumber"></span> / <span class="totalPages"></span></div>'''
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path="/usr/bin/google-chrome", args=["--no-sandbox"])
        pg = b.new_page()
        pg.goto(f"file://{html_path}")
        pg.wait_for_timeout(700)
        pg.pdf(path=str(pdf_path), width=f"{PAGE_MM[0]}mm", height=f"{PAGE_MM[1]}mm", print_background=True, display_header_footer=True,
               header_template=head, footer_template=foot, prefer_css_page_size=True)
        b.close()
    bgp = ROOT / "bg.pdf"
    c = canvas.Canvas(str(bgp), pagesize=big); c.setFillColor(HexColor("#000000")); c.rect(0, 0, big[0], big[1], stroke=0, fill=1); c.save()
    r = PdfReader(str(pdf_path)); w = PdfWriter()
    for page in r.pages:
        bg = PdfReader(str(bgp)).pages[0]
        bg.merge_transformed_page(page, Transformation().scale(ZOOM))
        w.add_page(bg)
    w.add_metadata({"/Title": running_title, "/Author": "PARADOXICA Ltd."})
    try:
        w.compress_identical_objects(remove_identicals=True, remove_orphans=True)
    except Exception as e:
        print("no dedupe:", e)
    w.write(str(pdf_path))
    import subprocess, shutil
    small = str(pdf_path) + ".small"
    if subprocess.run(["qpdf", "--object-streams=generate", "--recompress-flate", "--compression-level=9", str(pdf_path), small]).returncode in (0, 3):
        shutil.move(small, str(pdf_path))
    return len(r.pages)
