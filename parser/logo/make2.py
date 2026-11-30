from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.boundsPen import BoundsPen
import glob

FS = "/tmp/fs"
SCRIPTS = {
    "pinyon": glob.glob(f"{FS}/fontsource-pinyon-script-*/files/pinyon-script-latin-400-normal.woff")[0],
    "vibes": glob.glob(f"{FS}/fontsource-great-vibes-*/files/great-vibes-latin-400-normal.woff")[0],
    "playfair": glob.glob(f"{FS}/fontsource-playfair-display-*/files/playfair-display-latin-400-italic.woff")[0],
}
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"

def draw(font, text, x, base, size, fill, kern=0.0):
    """Paths for text set from x; returns (svg, end_x)."""
    gs, cmap, upm = font.getGlyphSet(), font.getBestCmap(), font["head"].unitsPerEm
    s = size / upm; out = []
    for ch in text:
        g = cmap[ord(ch)]; pen = SVGPathPen(gs); gs[g].draw(pen)
        out.append(f'<path d="{pen.getCommands()}" transform="translate({x:.1f},{base}) scale({s:.4f},{-s:.4f})" fill="{fill}"/>')
        x += gs[g].width * s + kern
    return "".join(out), x

def bounds(font, ch, size):
    gs, cmap, upm = font.getGlyphSet(), font.getBestCmap(), font["head"].unitsPerEm
    bp = BoundsPen(gs); gs[cmap[ord(ch)]].draw(bp); s = size / upm
    return [v * s for v in bp.bounds], gs[cmap[ord(ch)]].width * s

def logo(script_key, out, dark=True, mode="cut", script_size=230):
    sf, mf = TTFont(SCRIPTS[script_key]), TTFont(MONO)
    ink = "#F0F6FC" if dark else "#14171C"
    bg = "#0D1117" if dark else "#FFFFFF"
    pal = ({"var": "#FFA657", "op": "#FF7B72", "member": "#D2A8FF", "punct": "#E6EDF3", "gutter": "#6E7681",
            "r": "#7EE787", "caret": "#58A6FF", "comment": "#8B949E"} if dark else
           {"var": "#953800", "op": "#CF222E", "member": "#8250DF", "punct": "#1F2328", "gutter": "#8C959F",
            "r": "#116329", "caret": "#0969DA", "comment": "#6E7781"})
    x0, base = 70, 250
    mono_size = script_size * 0.62
    star, sx0 = draw(mf, "*", x0, base - mono_size * 0.05, mono_size, pal["op"])
    head, x = draw(sf, "Parse", sx0 + 4, base, script_size, ink)
    head = star + head
    (bx0, by0, bx1, by1), madv = bounds(mf, "r", mono_size)
    rx = x - 4
    mono_r, _ = draw(mf, "r", rx, base, mono_size, pal["r"])
    tail = mono_r
    if mode == "cut":
        script_r, _ = draw(sf, "r", x, base, script_size, ink)
        # diagonal through the last letter: script on the left, mono on the right
        lx0, lx1 = rx + madv * 0.25, rx + madv * 0.75
        tail = (f'<clipPath id="pz-l"><polygon points="0,0 {lx1:.1f},0 {lx0:.1f},400 0,400"/></clipPath>'
                f'<clipPath id="pz-r"><polygon points="{lx1:.1f},0 2000,0 2000,400 {lx0:.1f},400"/></clipPath>'
                f'<g clip-path="url(#pz-l)">{script_r}</g><g clip-path="url(#pz-r)">{mono_r}</g>')
    end = rx + madv
    # subheader: line number, then the code line, syntax highlighted, then the caret
    sub_size = script_size * 0.135
    sub_base = base + script_size * 0.36
    adv = mf["hmtx"][mf.getBestCmap()[ord("M")]][0] / mf["head"].unitsPerEm * sub_size
    lines = [[("1", "gutter"), ("   ", "punct"), ("ugly_src", "var"), ("->", "op"), ("syntax_highlighting", "member"), (";", "punct")],
             [("2", "gutter"), ("   ", "punct"), ("// Make ugly PDFs readable and editable", "comment")]]
    sub = []; widest = 0
    for n, line in enumerate(lines):
        lb = sub_base + n * sub_size * 1.6
        sx = x0 + 8
        for text, role in line:
            svg, sx = draw(mf, text, sx, lb, sub_size, pal[role]); sub.append(svg)
        widest = max(widest, sx)
    caret = f'<rect x="{sx + adv * 0.25:.1f}" y="{lb - sub_size * 0.8:.1f}" width="{sub_size * 0.09:.1f}" height="{sub_size * 1.02:.1f}" rx="1.5" fill="{pal["caret"]}"/>'
    sub_base = lb; sx = widest
    W = max(end, sx + adv) + 70; H = sub_base + 60
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W:.0f} {H:.0f}" width="{W:.0f}" height="{H:.0f}">'
           f'<rect width="100%" height="100%" rx="28" fill="{bg}"/>{head}{tail}{"".join(sub)}{caret}</svg>')
    open(out, "w").write(svg)
    return W, H

logo("pinyon", "parser-logo-dark.svg", True, "swap")
logo("pinyon", "parser-logo-light.svg", False, "swap")
