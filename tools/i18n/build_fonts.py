#!/usr/bin/env python3
"""Builds the game's fonts in art/fonts from the open-source originals (SIL OFL, Google Fonts):
downloads them (cached in /tmp/rs_fonts), fixes the weight of variable fonts, adds the missing
Latin letters to Lilita One (Skippin One, tools/build_skippin_font.py) and cuts every non-Latin
font down to the letters the game's text uses (i18n/*.json and the language names in
scripts/loc.gd). Run again after the translations change:
  python3 tools/i18n/build_fonts.py
"""
import glob, json, os, re, subprocess, sys, unicodedata, urllib.request
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CACHE = "/tmp/rs_fonts"
GF = "https://raw.githubusercontent.com/google/fonts/main/ofl/"
# out file: (google fonts path, weight or None)
FONTS = {
    "FiraSansCondensed-Black.ttf": ("firasanscondensed/FiraSansCondensed-Black.ttf", None),
    "MPLUSRounded1c-Black.ttf": ("mplusrounded1c/MPLUSRounded1c-Black.ttf", None),
    "Jua-Regular.ttf": ("jua/Jua-Regular.ttf", None),
    "NotoSansSC-Black.ttf": ("notosanssc/NotoSansSC%5Bwght%5D.ttf", 900),
    "NotoSansTC-Black.ttf": ("notosanstc/NotoSansTC%5Bwght%5D.ttf", 900),
    "BalooBhaijaan2-ExtraBold.ttf": ("baloobhaijaan2/BalooBhaijaan2%5Bwght%5D.ttf", 800),
    "Fredoka-Bold.ttf": ("fredoka/Fredoka%5Bwdth,wght%5D.ttf", 700),
    "Baloo2-ExtraBold.ttf": ("baloo2/Baloo2%5Bwght%5D.ttf", 800),
    "BalooDa2-ExtraBold.ttf": ("balooda2/BalooDa2%5Bwght%5D.ttf", 800),
    "BalooThambi2-ExtraBold.ttf": ("baloothambi2/BalooThambi2%5Bwght%5D.ttf", 800),
    "BalooTammudu2-ExtraBold.ttf": ("balootammudu2/BalooTammudu2%5Bwght%5D.ttf", 800),
    "BalooBhai2-ExtraBold.ttf": ("baloobhai2/BalooBhai2%5Bwght%5D.ttf", 800),
    "Kanit-Bold.ttf": ("kanit/Kanit-Bold.ttf", None),
}


def fetch(path):
    os.makedirs(CACHE, exist_ok=True)
    local = os.path.join(CACHE, path.replace("/", "_").replace("%5B", "[").replace("%5D", "]"))
    if not os.path.exists(local):
        urllib.request.urlretrieve(GF + path, local)
    return local


def static(path, weight):
    f = TTFont(fetch(path))
    if weight is not None and "fvar" in f:
        loc = {"wght": weight}
        if "wdth" in [a.axisTag for a in f["fvar"].axes]:
            loc["wdth"] = 100
        f = instancer.instantiateVariableFont(f, loc)
    return f


# Every character the game can show
chars = set(chr(c) for c in range(0x20, 0x7F))
chars |= set("·•…–—‘’“”«»×÷°%‰€£¥¡¿")
for p in glob.glob(os.path.join(ROOT, "i18n", "*.json")):
    if os.path.basename(p).startswith("_"):
        continue
    for k, v in json.load(open(p, encoding="utf-8")).items():
        chars |= set(k) | set(v)
chars |= set(re.findall(r'\["\w+", "([^"]+)"', open(os.path.join(ROOT, "scripts/loc.gd"), encoding="utf-8").read()) and
             "".join(re.findall(r'\["\w+", "([^"]+)"', open(os.path.join(ROOT, "scripts/loc.gd"), encoding="utf-8").read())))
# A shaper splits some letters into their parts (Thai SARA AM into NIKHAHIT + SARA AA, Indic
# two-part vowel signs) and looks the parts up: keep every part a letter decomposes into
for c in list(chars):
    parts = [c]
    while parts:
        d = unicodedata.decomposition(parts.pop()).split()
        for x in d:
            if not x.startswith("<"):
                ch = chr(int(x, 16))
                if ch not in chars:
                    chars.add(ch)
                    parts.append(ch)
chars |= {"\u0E4D", "\u0ECD"}  # Thai/Lao SARA AM = NIKHAHIT + SARA AA (not a canonical decomposition)
text = "".join(sorted(chars))

# Skippin One: Lilita One + the accented Latin letters (full, it is small)
out_dir = os.path.join(ROOT, "art", "fonts")
lil = fetch("lilitaone/LilitaOne-Regular.ttf")
baloo = os.path.join(CACHE, "Baloo2-ExtraBold-static.ttf")
static("baloo2/Baloo2%5Bwght%5D.ttf", 800).save(baloo)
subprocess.check_call([sys.executable, os.path.join(ROOT, "tools", "build_skippin_font.py"), lil, baloo,
                       os.path.join(out_dir, "SkippinOne-Regular.ttf")])

# Godot sizes a line by the tallest font in the whole fallback chain, so a fallback font with a
# taller line box would move every label in every language (English too). Each script font gets
# Skippin One's line box (Lilita One's: ascent 923, descent 220 per 1000 units), so every label
# sits exactly where it does in English; letters taller than the box still draw in full.
LINE_ASC, LINE_DESC = 923 / 1000.0, 220 / 1000.0


def same_line_box(f):
    upm = f["head"].unitsPerEm
    asc, desc = round(LINE_ASC * upm), round(LINE_DESC * upm)
    f["hhea"].ascent, f["hhea"].descent, f["hhea"].lineGap = asc, -desc, 0
    o = f["OS/2"]
    o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap = asc, -desc, 0
    o.usWinAscent, o.usWinDescent = asc, desc


# Scripts that are taller than Latin (Arabic dots, Indic vowel signs and stacked letters) would sit
# high in the English line box and run into whatever the English layout keeps just above or below a
# line. Their letters are scaled and moved so that, measured on the game's own shaped text:
#  - the weight of the ink sits at the same height as in the English text (CENTER, per 1000 units:
#    Skippin One's ink centre on the English strings is about 300, on capitals about 350);
#  - nearly all of it (5th to 95th percentile of each line's reach) stays inside LO..HI, the band
#    Skippin One's own letters use (-215 to 900 incl. accented capitals) plus a little.
# Marks and joins move with their letters. Scripts drawn like Latin (Cyrillic, Greek, Hebrew, CJK,
# Thai) stay as they are.
TALL = ("arabic", "devanagari", "bengali", "tamil", "telugu", "gujarati")
CENTER, LO, HI = 330.0, -250.0, 980.0


def font_langs():
    """Font file name -> the languages that use it first."""
    src = open(os.path.join(ROOT, "scripts/loc.gd"), encoding="utf-8").read()
    groups = dict(re.findall(r'^\t"(\w+)": "res://art/fonts/([^"]+)"', src, re.M))
    out = {}
    for code, grp in re.findall(r'^\t\["(\w+)", "[^"]+", "(\w+)"\]', src, re.M):
        if grp in TALL and grp in groups:
            out.setdefault(groups[grp], []).append(code)
    return out


def shaped_stats(path, langs):
    """(ink centre, 5th percentile low, 95th percentile high) per 1000 units over the game's text."""
    import uharfbuzz as hb
    from fontTools.pens.boundsPen import BoundsPen
    from fontTools.pens.statisticsPen import StatisticsPen
    font = hb.Font(hb.Face(hb.Blob.from_file_path(path)))
    tt = TTFont(path)
    gs, order, upm = tt.getGlyphSet(), tt.getGlyphOrder(), tt["head"].unitsPerEm
    cache = {}

    def glyph(gid):
        if gid not in cache:
            st = StatisticsPen(glyphset=gs)
            gs[order[gid]].draw(st)
            b = BoundsPen(gs)
            gs[order[gid]].draw(b)
            cache[gid] = (abs(st.area), st.meanY, b.bounds)
        return cache[gid]
    area = moment = 0.0
    lows, highs = [], []
    for L in langs:
        for v in json.load(open(os.path.join(ROOT, "i18n", L + ".json"), encoding="utf-8")).values():
            for line in str(v).split("\n"):
                if not line.strip():
                    continue
                buf = hb.Buffer()
                buf.add_str(line)
                buf.guess_segment_properties()
                hb.shape(font, buf)
                lo, hi = 1e9, -1e9
                for info, pos in zip(buf.glyph_infos, buf.glyph_positions):
                    a, my, b = glyph(info.codepoint)
                    if info.codepoint == 0 or not b:
                        continue
                    area += a
                    moment += a * (my + pos.y_offset)
                    lo, hi = min(lo, b[1] + pos.y_offset), max(hi, b[3] + pos.y_offset)
                if lo < 1e9:
                    lows.append(lo)
                    highs.append(hi)
    lows.sort()
    highs.sort()
    k = 1000.0 / upm
    return moment / area * k, lows[int(0.05 * (len(lows) - 1))] * k, highs[int(0.95 * (len(highs) - 1))] * k


def fit_envelope(f, name, langs):
    from fontTools.ttLib.scaleUpem import scale_upem
    tmp = os.path.join(CACHE, "_shape_" + name)
    f.save(tmp)
    c, a, z = shaped_stats(tmp, langs)
    k = min(1.0, (HI - CENTER) / max(1.0, z - c), (CENTER - LO) / max(1.0, c - a))
    t = CENTER - k * c
    upm = f["head"].unitsPerEm
    if k < 0.999:
        scale_upem(f, round(upm / k))
    upm = f["head"].unitsPerEm
    dy = round(t * upm / 1000.0)
    if dy:
        glyf = f["glyf"]
        for g in glyf.keys():
            gl = glyf[g]
            if gl.numberOfContours > 0:
                cs = gl.coordinates
                for i in range(len(cs)):
                    cs[i] = (cs[i][0], cs[i][1] + dy)
                gl.recalcBounds(glyf)
        for g in glyf.keys():
            if glyf[g].isComposite():
                glyf[g].recalcBounds(glyf)
    print("  %-30s %s centre %d, reach %d..%d -> scale %.2f, move %+d" % (name, ",".join(langs), c, a, z, k, t))


LANGS_OF = font_langs()
for name, (path, weight) in FONTS.items():
    f = static(path, weight)
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.name_IDs = ["*"]
    opts.name_languages = ["*"]
    opts.notdef_outline = True
    opts.glyph_names = False
    opts.hinting = False
    s = subset.Subsetter(opts)
    s.populate(text=text)
    s.subset(f)
    if name in LANGS_OF:
        fit_envelope(f, name, LANGS_OF[name])
    same_line_box(f)
    dest = os.path.join(out_dir, name)
    f.save(dest)
    print("%-32s %8d bytes" % (name, os.path.getsize(dest)))
