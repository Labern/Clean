from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
import glob, sys

FS = "/tmp/fs"
def find(pat): return glob.glob(f"{FS}/{pat}")[0]
SERIFS = {
    "cormorant": find("fontsource-cormorant-garamond-*/files/cormorant-garamond-latin-500-normal.woff"),
    "bodoni": find("fontsource-bodoni-moda-*/files/bodoni-moda-latin-400-normal.woff"),
    "playfair": find("fontsource-playfair-display-*/files/playfair-display-latin-400-normal.woff"),
    "dmserif": find("fontsource-dm-serif-display-*/files/dm-serif-display-latin-400-normal.woff"),
}
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"

def draw(font, text, x, base, size, fill):
    gs, cmap, upm = font.getGlyphSet(), font.getBestCmap(), font["head"].unitsPerEm
    s = size / upm; out = []
    for ch in text:
        g = cmap[ord(ch)]; pen = SVGPathPen(gs); gs[g].draw(pen)
        out.append(f'<path d="{pen.getCommands()}" transform="translate({x:.1f},{base:.1f}) scale({s:.4f},{-s:.4f})" fill="{fill}"/>')
        x += gs[g].width * s
    return "".join(out), x

def logo(key, out, dark=True, size=220):
    sf, mf = TTFont(SERIFS[key]), TTFont(MONO)
    ink = "#F0F6FC" if dark else "#14171C"; bg = "#0D1117" if dark else "#FFFFFF"
    p = ({"var": "#FFA657", "op": "#FF7B72", "member": "#D2A8FF", "punct": "#E6EDF3", "r": "#7EE787", "comment": "#8B949E"}
         if dark else {"var": "#953800", "op": "#CF222E", "member": "#8250DF", "punct": "#1F2328", "r": "#116329", "comment": "#6E7781"})
    x0, base = 70, 240
    mono = size * 0.6
    star, x = draw(mf, "*", x0, base - mono * 0.02, mono, p["op"])
    word, x = draw(sf, "Parse", x + 2, base, size, ink)
    r, x = draw(mf, "r", x - mono * 0.06, base, mono, p["r"])
    semi, x = draw(mf, ";", x - mono * 0.16, base, mono, p["punct"])
    end = x
    sub = size * 0.13; lh = sub * 1.65; sb = base + size * 0.34
    l1, e1 = draw(mf, "ugly_src", x0 + 6, sb, sub, p["var"])
    l2, e1 = draw(mf, "->", e1, sb, sub, p["op"])
    l3, e1 = draw(mf, "syntax_highlighting", e1, sb, sub, p["member"])
    l4, e1 = draw(mf, ";", e1, sb, sub, p["punct"])
    c, e2 = draw(mf, "// Make ugly PDFs readable and editable", x0 + 6, sb + lh, sub, p["comment"])
    W = max(end, e1, e2) + 95; H = sb + lh + 60
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W:.0f} {H:.0f}" width="{W:.0f}" height="{H:.0f}">'
           f'<rect width="100%" height="100%" rx="28" fill="{bg}"/>{star}{word}{r}{semi}{l1}{l2}{l3}{l4}{c}</svg>')
    open(out, "w").write(svg)

if __name__ == "__main__":
    logo("bodoni", "parser-logo-dark.svg", True)
    logo("bodoni", "parser-logo-light.svg", False)
