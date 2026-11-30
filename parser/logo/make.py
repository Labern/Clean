from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.boundsPen import BoundsPen
import sys

def glyph(font, ch):
    gs = font.getGlyphSet(); name = font.getBestCmap()[ord(ch)]
    pen = SVGPathPen(gs); gs[name].draw(pen); bp = BoundsPen(gs); gs[name].draw(bp)
    return pen.getCommands(), gs[name].width, bp.bounds

SERIFS = {"crimson": "/usr/share/fonts/truetype/google-fonts/ofl/crimsontext/CrimsonText-Regular.ttf",
          "crimson-i": "/usr/share/fonts/truetype/google-fonts/ofl/crimsontext/CrimsonText-Italic.ttf",
          "baskerville": None}
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"

def logo(serif_path, out, dark, colours, word="Parser", cursor=True, split=(0.40, 0.62), rounded=True):
    sf, mf = TTFont(serif_path), TTFont(MONO)
    su, mu = sf["head"].unitsPerEm, mf["head"].unitsPerEm
    size = 200.0
    cell = mf["hmtx"][mf.getBestCmap()[ord("M")]][0] / mu * size * 1.0
    pad_x, base = 60, 250
    W = pad_x * 2 + cell * len(word) + (cell * 0.45 if cursor else 0)
    H = 340
    ink = "#F0F6FC" if dark else "#14171C"
    caret = "#58A6FF" if dark else "#0969DA"
    bg = "#0D1117" if dark else "#FFFFFF"
    x0 = W * split[0]; x1 = W * split[1]
    serif_parts, mono_parts = [], []
    for i, ch in enumerate(word):
        cx = pad_x + cell * i + cell / 2
        d, adv, b = glyph(sf, ch); s = size * 1.18 / su
        gx = cx - adv * s / 2
        serif_parts.append(f'<path d="{d}" transform="translate({gx:.1f},{base}) scale({s:.4f},{-s:.4f})" fill="{ink}"/>')
        d, adv, b = glyph(mf, ch); s = size / mu
        gx = cx - adv * s / 2
        mono_parts.append(f'<path d="{d}" transform="translate({gx:.1f},{base}) scale({s:.4f},{-s:.4f})" fill="{colours[i % len(colours)]}"/>')
    cur = ""
    if cursor:
        cxp = pad_x + cell * len(word) + cell * 0.12
        cur = f'<rect x="{cxp:.1f}" y="{base - size * 0.78:.1f}" width="{size * 0.045:.1f}" height="{size * 0.98:.1f}" rx="2" fill="{caret}"/>'
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W:.0f} {H}" width="{W:.0f}" height="{H}">
<defs>
<clipPath id="serif"><polygon points="0,0 {x1:.1f},0 {x0:.1f},{H} 0,{H}"/></clipPath>
<clipPath id="mono"><polygon points="{x1:.1f},0 {W:.0f},0 {W:.0f},{H} {x0:.1f},{H}"/></clipPath>
</defs>
<rect width="100%" height="100%" fill="{bg}" rx="{28 if rounded else 0}"/>
<g clip-path="url(#serif)">{''.join(serif_parts)}</g>
<g clip-path="url(#mono)">{''.join(mono_parts)}{cur}</g>
</svg>'''
    open(out, "w").write(svg)

DARK = ["#FF7B72", "#D2A8FF", "#79C0FF", "#FFA657", "#A5D6FF", "#7EE787"]
LIGHT = ["#CF222E", "#8250DF", "#0550AE", "#953800", "#0A3069", "#116329"]
logo(SERIFS["crimson-i"], "parser-logo-dark.svg", True, DARK)
logo(SERIFS["crimson-i"], "parser-logo-light.svg", False, LIGHT)
logo(SERIFS["crimson-i"], "parser-tile.svg", True, DARK, rounded=False)
