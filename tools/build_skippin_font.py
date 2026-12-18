#!/usr/bin/env python3
"""Build Skippin One: Lilita One (OFL) plus the accented Latin letters it lacks.

Lilita One has no breve, dot above, ogonek, macron, double acute, comma below, horn or hook, so
letters like Turkish ğ ş İ, Polish ą ę ś, Czech ě ř ů, Romanian ș ț and all of Vietnamese are
missing. This script adds them as composites of Lilita's own base letters with Lilita's own marks
where it has them (acute, grave, circumflex, caron, ring, tilde, dieresis, cedilla) and marks taken
from Baloo 2 ExtraBold (OFL) for the rest. The result is renamed (OFL Reserved Font Name "Lilita").

  python3 tools/build_skippin_font.py <LilitaOne-Regular.ttf> <Baloo2-ExtraBold.ttf> <out.ttf>
"""
import sys
import unicodedata
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib.tables._g_l_y_f import GlyphComponent, Glyph

lil = TTFont(sys.argv[1])
bal = TTFont(sys.argv[2])
out_path = sys.argv[3]

glyf = lil["glyf"]
hmtx = lil["hmtx"]
cmap = lil.getBestCmap()
bcmap = bal.getBestCmap()
bgs = bal.getGlyphSet()

CAP_SHIFT = 200  # Lilita's capital accents sit 200 units above the lowercase ones
GAP = 19         # Lilita's gap between x-height and an accent
CAPS_TOP = 699
X_TOP = 510

# Combining mark -> (source, glyph or codepoint, placement)
LIL_MARKS = {0x301: "acute", 0x300: "grave", 0x302: "circumflex", 0x30C: "caron", 0x30A: "ring",
             0x303: "tilde", 0x308: "dieresis", 0x327: "cedilla", 0x312: "quoteleft"}
BAL_MARKS = {0x306: 0x2D8, 0x307: 0x2D9, 0x328: 0x2DB, 0x304: 0xAF, 0x30B: 0x2DD,
             0x326: 0x326, 0x31B: 0x31B, 0x323: 0x323, 0x309: 0x309}
BELOW = {0x327, 0x328, 0x326, 0x323}


def bounds(name):
    g = glyf[name]
    g.recalcBounds(glyf)
    return g.xMin, g.yMin, g.xMax, g.yMax


def add_simple_from_baloo(cp, new_name, target_w):
    """Copy a Baloo mark, scaled so its width matches target_w, with its ink left at x=0, y=0."""
    gname = bal.getBestCmap().get(cp)
    if gname is None:
        raise SystemExit("Baloo 2 lacks U+%04X" % cp)
    from fontTools.pens.boundsPen import BoundsPen
    bp = BoundsPen(bgs)
    bgs[gname].draw(bp)
    x0, y0, x1, y1 = bp.bounds
    s = target_w / max(1, (x1 - x0))
    s = min(s, 1.25)
    pen = TTGlyphPen({})
    tp = TransformPen(pen, (s, 0, 0, s, -x0 * s, -y0 * s))
    rec = DecomposingRecordingPen(bgs)
    bgs[gname].draw(rec)
    rec.replay(tp)
    g = pen.glyph()
    glyf[new_name] = g
    hmtx[new_name] = (int((x1 - x0) * s), 0)
    lil.setGlyphOrder(lil.getGlyphOrder() + [new_name]) if new_name not in lil.getGlyphOrder() else None
    return new_name


MARK_W = {0x306: 230, 0x307: 95, 0x328: 150, 0x304: 230, 0x30B: 260, 0x326: 95, 0x31B: 120,
          0x323: 95, 0x309: 130}
mark_glyph = {}
for cm, src in BAL_MARKS.items():
    mark_glyph[cm] = add_simple_from_baloo(src, "skp_mark%04X" % cm, MARK_W[cm])
for cm, n in LIL_MARKS.items():
    mark_glyph[cm] = n
# Lilita's own dot of the i, as a dot above (keeps the i's dot shape)
mark_glyph[0x307] = mark_glyph[0x307]


def name_for(cp):
    return "uni%04X" % cp


def compose(cp):
    ch = chr(cp)
    d = unicodedata.normalize("NFD", ch)
    base_ch, marks = d[0], [ord(m) for m in d[1:]]
    if not marks:
        return False
    base_cp = ord(base_ch)
    if base_ch == "i" and any(m not in BELOW for m in marks):
        base_cp = 0x131
    if base_ch == "j" and any(m not in BELOW for m in marks):
        return False
    if base_cp not in cmap:
        return False
    base = cmap[base_cp]
    bx0, by0, bx1, by1 = bounds(base)
    cx = (bx0 + bx1) / 2
    is_cap = base_ch.isupper()
    comps = []
    if marks == [0x30C] and base_ch in "dtlL":
        # Czech/Slovak ď ť ľ Ľ: an apostrophe-like caron beside the stem
        qx0, qy0, qx1, qy1 = bounds("quoteright")
        dx = bx1 - qx0 - (25 if base_ch == "t" else 5)
        dy = (by1 if base_ch != "t" else 700) - qy1
        g = Glyph()
        g.numberOfContours = -1
        bc = GlyphComponent(); bc.glyphName, bc.x, bc.y, bc.flags = base, 0, 0, 0x4
        qc = GlyphComponent(); qc.glyphName, qc.x, qc.y, qc.flags = "quoteright", int(dx), int(dy), 0x4
        g.components = [bc, qc]
        n = name_for(cp)
        glyf[n] = g
        adv, lsb = hmtx[base]
        hmtx[n] = (max(adv, int(dx + qx1 + 20)), lsb)
        return n
    if base_ch == "g" and marks == [0x327]:
        # Latvian ģ: a turned comma above
        marks = [0x312]
        mark_glyph[0x312] = "quoteleft"
    top = (by1 if base_ch in "bdfhklt" or is_cap else X_TOP)
    stack_top = None
    for i, m in enumerate(marks):
        if m not in mark_glyph:
            return False
        mg = mark_glyph[m]
        mx0, my0, mx1, my1 = bounds(mg)
        mw = mx1 - mx0
        if m == 0x31B:  # horn: at the top right of o / u
            dx = bx1 - mx0 - mw * 0.55
            dy = (CAPS_TOP if is_cap else X_TOP) - my0 - 80
        elif m in BELOW:
            if m == 0x327:  # Lilita cedilla is drawn in place under a c
                dx = cx - (mx0 + mw / 2)
                dy = 0
            elif m == 0x328:  # ogonek at the bottom right
                dx = bx1 - mx1 - 10
                dy = by0 - my1 + 60 - (0 if by0 < 0 else 0)
                dy = -my1 + 40
            else:  # comma / dot below
                dx = cx - (mx0 + mw / 2)
                dy = -40 - my1 if by0 > -30 else by0 - 40 - my1
        else:
            if m in LIL_MARKS:
                # Lilita's marks are placed for lowercase already: centre them, lift for caps/ascenders
                dx = cx - (mx0 + mw / 2)
                lift = 0
                if is_cap:
                    lift = CAP_SHIFT
                elif top > X_TOP + 50:
                    lift = top - X_TOP
                dy = lift
                if stack_top is not None:
                    dy = stack_top + GAP - my0
            else:
                dx = cx - (mx0 + mw / 2)
                base_top = (stack_top if stack_top is not None else (CAPS_TOP if is_cap else max(top, X_TOP)))
                dy = base_top + GAP + 6 - my0
            # Vietnamese: acute/grave/hook beside a circumflex, not on top of it
            if stack_top is not None and i > 0 and marks[i - 1] == 0x302 and m in (0x301, 0x300, 0x309):
                dx += mw * 0.75
                dy -= 90
        comps.append((mg, int(round(dx)), int(round(dy))))
        if m not in BELOW and m != 0x31B:
            stack_top = int(round(dy)) + my1
    g = Glyph()
    g.numberOfContours = -1
    g.components = []
    bc = GlyphComponent()
    bc.glyphName, bc.x, bc.y, bc.flags = base, 0, 0, 0x4  # ROUND_XY_TO_GRID
    g.components.append(bc)
    for mg, x, y in comps:
        c = GlyphComponent()
        c.glyphName, c.x, c.y, c.flags = mg, x, y, 0x4
        g.components.append(c)
    n = name_for(cp)
    glyf[n] = g
    hmtx[n] = hmtx[base]
    return n


new_cmap = {}
wanted = list(range(0x100, 0x180)) + [0x218, 0x219, 0x21A, 0x21B] + list(range(0x1EA0, 0x1EFA)) + \
    [0x1A0, 0x1A1, 0x1AF, 0x1B0]
for cp in wanted:
    if cp in cmap:
        continue
    n = compose(cp)
    if n:
        new_cmap[cp] = n

# Letters with no decomposition
def transformed(new, src, xx, yy, dx, dy, adv_src):
    g = Glyph()
    g.numberOfContours = -1
    c = GlyphComponent()
    c.glyphName, c.x, c.y, c.flags = src, dx, dy, 0x4
    c.transform = [[xx, 0], [0, yy]]
    g.components = [c]
    glyf[new] = g
    hmtx[new] = hmtx[adv_src]
    return new

# French puts a no-break space before ! ? : and Lilita One has none: the plain space glyph
if 0xA0 not in cmap:
    new_cmap[0xA0] = cmap[0x20]
# Word joiner: Korean keeps a number and its syllables together with it; it has no width and no ink
if 0x2060 not in cmap:
    wj = Glyph()
    wj.numberOfContours = 0
    glyf["uni2060"] = wj
    hmtx["uni2060"] = (0, 0)
    new_cmap[0x2060] = "uni2060"
ex0, ey0, ex1, ey1 = bounds("e")
new_cmap[0x259] = transformed("uni0259", "e", -1, -1, ex0 + ex1, ey0 + ey1, "e")  # ə
Ex0, Ey0, Ex1, Ey1 = bounds("O")
s = (CAPS_TOP + 10) / (ey1 - ey0)
new_cmap[0x18F] = transformed("uni018F", "e", -s, -s, int((ex0 + ex1) * s * 0.5 + (Ex0 + Ex1) / 2), int(ey1 * s), "O")  # Ə
# Đ looks like Ð; đ is d with a short bar through the stem
new_cmap[0x110] = "Eth"
dx0, dy0, dx1, dy1 = bounds("d")
hx0, hy0, hx1, hy1 = bounds("hyphen")
g = Glyph(); g.numberOfContours = -1
bc = GlyphComponent(); bc.glyphName, bc.x, bc.y, bc.flags = "d", 0, 0, 0x4
hc = GlyphComponent(); hc.glyphName, hc.flags = "hyphen", 0x4
sx = 0.75
hc.transform = [[sx, 0], [0, 0.8]]
hc.x = int(dx1 - 45 - (hx1 - hx0) * sx / 2 - hx0 * sx)
hc.y = int(600 - hy0 * 0.8 - (hy1 - hy0) * 0.4)
g.components = [bc, hc]
glyf["uni0111"] = g
hmtx["uni0111"] = (max(hmtx["d"][0], int(hc.x + hx1 * sx + 10)), hmtx["d"][1])
new_cmap[0x111] = "uni0111"

glyph_order = lil.getGlyphOrder()
for n in list(new_cmap.values()):
    if n not in glyph_order:
        glyph_order.append(n)
lil.setGlyphOrder(glyph_order)
for t in lil["cmap"].tables:
    if t.isUnicode():
        for cp, n in new_cmap.items():
            if t.format == 4 and cp > 0xFFFF:
                continue
            t.cmap[cp] = n

# Rename (OFL Reserved Font Name)
for rec in lil["name"].names:
    if rec.nameID in (1, 4, 16, 18):
        rec.string = "Skippin One" if rec.nameID != 4 else "Skippin One Regular"
    elif rec.nameID == 6:
        rec.string = "SkippinOne-Regular"
    elif rec.nameID == 3:
        rec.string = "SkippinOne-Regular;derived from Lilita One"
lil.save(out_path)
print("added", len(new_cmap), "letters ->", out_path)
missing = [hex(cp) for cp in wanted if cp not in cmap and cp not in new_cmap]
print("still missing:", " ".join(chr(int(c, 16)) for c in missing))
