#!/usr/bin/env python3
"""Builds the game's fonts in art/fonts from the open-source originals (SIL OFL, Google Fonts):
downloads them (cached in /tmp/rs_fonts), fixes the weight of variable fonts, adds the missing
Latin letters to Lilita One (Skippin One, tools/build_skippin_font.py) and cuts every non-Latin
font down to the letters the game's text uses (i18n/*.json and the language names in
scripts/loc.gd). Run again after the translations change:
  python3 tools/i18n/build_fonts.py
"""
import glob, json, os, re, subprocess, sys, urllib.request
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
    same_line_box(f)
    dest = os.path.join(out_dir, name)
    f.save(dest)
    print("%-32s %8d bytes" % (name, os.path.getsize(dest)))
