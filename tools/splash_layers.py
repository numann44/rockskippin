"""Cut the animated intro layers out of the approved boot splash.

The boot splash (art/ui/boot_splash.png) is one flat picture. The animated
intro shows the same picture come alive, so its first frame must match the
still exactly. Instead of redrawing anything, this tool lifts each moving
element out of the still itself and writes:

  art/ui/intro/intro_<name>.png  one transparent layer per element (only its box)
  art/ui/intro/intro_plate.png   the still with those elements removed (stand-in
                                 plate until the hand-made clean plate arrives)
  layers.json                    where each layer sits on the 1080x1920 still
                                 (copy the boxes into BOXES in scripts/intro.gd)

How it works: the sky and the lake are smooth, near-horizontal gradients, so for
each element the background behind it is estimated per row by blending the
colours just left and right of its box. Pixels that differ from that estimate
belong to the element; alpha comes from how much they differ, and the colour is
un-mixed from the known background so edges stay clean on any backdrop.

Usage: python3 -I tools/splash_layers.py <splash.png> <out_dir>
"""

import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

# name: (x0, y0, x1, y1) on the 1080x1920 still, generous boxes around each element
BOXES = {
	"logo": (222, 248, 858, 566),
	"airship": (164, 684, 342, 876),
	"crystal": (474, 690, 852, 900),
	"cat_boat": (152, 1152, 368, 1280),
	"golden": (680, 1222, 926, 1392),
	"splash_small": (520, 1272, 670, 1360),
	"classic": (396, 1404, 752, 1666),
	"splash_big": (154, 1444, 362, 1636),
}

# Stones whose flat shadow on the water becomes its own layer (it stays on the water while the stone hops)
WITH_SHADOW = ("golden", "classic")

SIDE = 10  # width of the strips left/right of a box used to estimate the background
HARD = 34.0  # colour distance at which a pixel is fully the element
SOFT = 12.0  # below this a pixel is background


def estimate_bg(img: np.ndarray, box) -> np.ndarray:
	x0, y0, x1, y1 = box
	left = np.median(img[y0:y1, max(0, x0 - SIDE):x0], axis=1)
	right = np.median(img[y0:y1, x1:min(img.shape[1], x1 + SIDE)], axis=1)
	t = np.linspace(0.0, 1.0, x1 - x0)[None, :, None]
	return left[:, None, :] * (1.0 - t) + right[:, None, :] * t


def cut(img: np.ndarray, box):
	x0, y0, x1, y1 = box
	crop = img[y0:y1, x0:x1]
	bg = estimate_bg(img, box)
	dist = np.sqrt(((crop - bg) ** 2).sum(axis=2))
	core = dist > HARD
	core = ndimage.binary_closing(core, iterations=3)
	core = ndimage.binary_fill_holes(core)
	lab, n = ndimage.label(core)
	if n > 1:
		sizes = ndimage.sum(core, lab, range(1, n + 1))
		keep = np.isin(lab, 1 + np.nonzero(sizes >= max(40, sizes.max() * 0.004))[0])
		core = keep
	near = ndimage.binary_dilation(core, iterations=3)
	alpha = np.clip((dist - SOFT) / (HARD - SOFT), 0.0, 1.0)
	alpha = np.where(core, 1.0, np.where(near, alpha, 0.0))
	a = np.maximum(alpha, 1e-3)[..., None]
	color = np.clip((crop - (1.0 - a) * bg) / a, 0, 255)
	rgba = np.dstack([color, alpha * 255.0]).astype(np.uint8)
	return rgba, bg, near, dist, crop


def split_shadow(name, rgba, dist, crop, bg):
	"""The soft flat blob under a stone is its shadow: move it to <name>_shadow.

	Shadows are faint, so they get their own, lower thresholds, looked for only
	below the stone's body."""
	body = rgba[..., 3] > 0
	lab, n = ndimage.label(body)
	sizes = ndimage.sum(body, lab, range(1, n + 1))
	stone_mask = lab == 1 + int(np.argmax(sizes))
	rows = np.nonzero(stone_mask.any(axis=1))[0]
	cols = np.nonzero(stone_mask.any(axis=0))[0]
	band = np.zeros_like(body)
	band[int(rows[0] + (rows[-1] - rows[0]) * 0.75):, cols[0]:cols[-1] + 1] = True
	shade = (dist > 6.0) & band & ~ndimage.binary_dilation(stone_mask, iterations=2)
	shade = ndimage.binary_fill_holes(ndimage.binary_closing(shade, iterations=3))
	lab2, n2 = ndimage.label(shade)
	if n2:
		sizes2 = ndimage.sum(shade, lab2, range(1, n2 + 1))
		shade = lab2 == 1 + int(np.argmax(sizes2))
	shade_near = ndimage.binary_dilation(shade, iterations=3)
	alpha = np.where(shade_near, np.clip((dist - 2.0) / 10.0, 0.0, 1.0), 0.0)
	a = np.maximum(alpha, 1e-3)[..., None]
	color = np.clip((crop - (1.0 - a) * bg) / a, 0, 255)
	shadow_rgba = np.dstack([color, alpha * 255.0]).astype(np.uint8)
	stone = rgba.copy()
	stone[~ndimage.binary_dilation(stone_mask, iterations=3), 3] = 0
	return {name: stone, name + "_shadow": shadow_rgba}, shade_near


def main() -> None:
	src, out = sys.argv[1], sys.argv[2]
	os.makedirs(out, exist_ok=True)
	img = np.asarray(Image.open(src).convert("RGB")).astype(np.float64)
	plate = img.copy()
	meta = {}
	for name, box in BOXES.items():
		rgba, bg, near, dist, crop = cut(img, box)
		x0, y0, x1, y1 = box
		region = plate[y0:y1, x0:x1]
		parts = {name: rgba}
		if name in WITH_SHADOW:
			parts, shade_near = split_shadow(name, rgba, dist, crop, bg)
			near = near | shade_near
		region[near] = bg[near]
		for part, layer in parts.items():
			Image.fromarray(layer, "RGBA").save(os.path.join(out, "intro_%s.png" % part))
			meta[part] = {"x": x0, "y": y0, "w": x1 - x0, "h": y1 - y0}
	Image.fromarray(plate.astype(np.uint8), "RGB").save(os.path.join(out, "intro_plate.png"))
	with open(os.path.join(out, "layers.json"), "w") as f:
		json.dump(meta, f, indent=1)


if __name__ == "__main__":
	main()
