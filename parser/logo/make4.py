from make3 import SERIFS, MONO, draw
import glob
SERIFS["bodoni-i"] = glob.glob("/tmp/fs/fontsource-bodoni-moda-*/files/bodoni-moda-latin-400-italic.woff")[0]
from fontTools.ttLib import TTFont

def logo(out, dark=True, size=220, key="bodoni-i", plus=False, code=True):
    sf, mf = TTFont(SERIFS[key]), TTFont(MONO)
    ink = "#F0F6FC" if dark else "#14171C"; bg = "#0D1117" if dark else "#FFFFFF"
    p = ({"var": "#FFA657", "op": "#FF7B72", "member": "#D2A8FF", "punct": "#E6EDF3", "comment": "#8B949E", "type": "#FFA657", "plain": "#E6EDF3", "func": "#D2A8FF", "kw": "#FF7B72", "b1": "#FFD700"}
         if dark else {"var": "#953800", "op": "#CF222E", "member": "#8250DF", "punct": "#1F2328", "comment": "#6E7781", "type": "#953800", "plain": "#1F2328", "func": "#8250DF", "kw": "#CF222E", "b1": "#0431FA"})
    x0, base = 70, 250
    mono = size * 0.52
    # the * sits high on the left, where a dereference operator goes
    star, x = draw(mf, "*", x0, base - size * 0.40, mono, p["op"])
    word, x = draw(sf, "Parser", x - mono * 0.05, base, size, ink)
    if plus:  # ++ in the operator colour, before the ;
        pp, x = draw(mf, "++", x + 4, base - mono * 0.02, mono, p["op"])
    else:
        pp = ""
    semi, end = draw(mf, ";", x + 2, base, mono, p["punct"])
    sub = size * 0.115; lh = sub * 1.55; sb = base + size * 0.36
    lines = [[("pdf", "type"), ("*", "op"), (" ", "plain"), ("parser", "func"), ("(", "b1"), ("pdf", "type"), ("&", "op"),
              (" ugly_src", "plain"), (")", "b1")],
             [("{", "b1")],
             [("    // Interactive code, line printing, and syntax highlighting", "comment")],
             [("    return", "kw"), (" pretty", "plain"), ("->", "op"), ("out", "member"), (";", "punct")],
             [("}", "b1")]]
    if not code:
        lines = []
    sub_svg, widest = [], 0
    for n, line in enumerate(lines):
        sx = x0 + 6
        for text, role in line:
            svg, sx = draw(mf, text, sx, sb + n * lh, sub, p[role]); sub_svg.append(svg)
        widest = max(widest, sx)
    W = max(end, widest) + 80; H = (sb + lh * (len(lines) - 1) + 60) if lines else base + 70
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W:.0f} {H:.0f}" width="{W:.0f}" height="{H:.0f}">'
           f'<rect width="100%" height="100%" rx="28" fill="{bg}"/>{star}{word}{pp}{semi}{"".join(sub_svg)}</svg>')
    open(out, "w").write(svg)

if __name__ == "__main__":
    logo("parser-logo-dark.svg", True)
    logo("parser-logo-light.svg", False)
    logo("parserpp-logo-dark.svg", True, plus=True)
    logo("parserpp-logo-light.svg", False, plus=True)
    logo("parserpp-mark-dark.svg", True, plus=True, code=False)
    logo("parser-mark-dark.svg", True, code=False)
    logo("parser-mark-light.svg", False, code=False)
    logo("parserpp-mark-light.svg", False, plus=True, code=False)
