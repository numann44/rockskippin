"""Review sheets for tests/screen_fit.gd stills: one sheet per screen, every phone shape side by side
at the same scale (taller phones stand taller), the camera cutout / gesture bar areas tinted red.

  python3 tools/fit_sheet.py /tmp/fit/before /tmp/fit/sheets-before [/tmp/fit/after /tmp/fit/sheets-ba]

With two folders the sheet has a BEFORE row over an AFTER row.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

SIZES = [("16x9", 0, 0), ("18x9", 0, 0), ("19.5x9", 0, 0), ("20x9", 0, 0), ("21x9", 0, 0),
         ("notch", 162, 93), ("punch", 110, 48)]
NAMES = {"16x9": "16:9", "18x9": "18:9", "19.5x9": "19.5:9", "20x9": "20:9", "21x9": "21:9",
         "notch": "19.5:9 notch", "punch": "20:9 punch-hole"}
SCALE = 0.3
GAP = 24


def font(px):
    for f in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, px)
    return ImageFont.load_default()


def row(folder, screen):
    tiles = []
    for sid, top, bot in SIZES:
        p = os.path.join(folder, sid, screen + ".jpg")
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGB")
        w, h = im.size
        if top or bot:
            ov = Image.new("RGBA", im.size, (0, 0, 0, 0))
            d = ImageDraw.Draw(ov)
            d.rectangle([0, 0, w, top], fill=(255, 0, 0, 90))
            d.rectangle([0, h - bot, w, h], fill=(255, 0, 0, 90))
            im = Image.alpha_composite(im.convert("RGBA"), ov).convert("RGB")
        im = im.resize((int(w * SCALE), int(h * SCALE)), Image.LANCZOS)
        tiles.append((sid, im))
    return tiles


def main():
    args = sys.argv[1:]
    pairs = [(args[i], args[i + 1]) for i in range(0, len(args), 2)]
    if len(pairs) == 1:
        src, dst = pairs[0]
        rows_src = [("", src)]
    else:
        (before, _), (after, dst) = pairs
        rows_src = [("BEFORE", before), ("AFTER", after)]
    os.makedirs(dst, exist_ok=True)
    screens = sorted(f[:-4] for f in os.listdir(os.path.join(rows_src[-1][1], "16x9")) if f.endswith(".jpg"))
    label_f = font(26)
    head_f = font(40)
    for screen in screens:
        rows = [(tag, row(folder, screen)) for tag, folder in rows_src]
        rw = max(sum(t.width for _, t in tiles) + GAP * (len(tiles) + 1) for _, tiles in rows)
        rh = [max(t.height for _, t in tiles) + 50 for _, tiles in rows]
        H = 70 + sum(rh) + GAP * len(rows)
        sheet = Image.new("RGB", (rw + (150 if len(rows) > 1 else 0), H), (34, 34, 40))
        d = ImageDraw.Draw(sheet)
        d.text((GAP, 14), screen, fill=(255, 255, 255), font=head_f)
        y = 70
        for (tag, tiles), h in zip(rows, rh):
            x = GAP
            if tag:
                d.text((GAP, y + h // 2), tag, fill=(255, 210, 90), font=label_f)
                x = 150
            for sid, t in tiles:
                d.text((x, y), NAMES[sid], fill=(220, 220, 220), font=label_f)
                sheet.paste(t, (x, y + 40))
                x += t.width + GAP
            y += h + GAP
        sheet.save(os.path.join(dst, screen + ".jpg"), quality=85)
        print("sheet", screen)


if __name__ == "__main__":
    main()
