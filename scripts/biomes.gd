extends RefCounted
## Per-map identity (art packs 15-22): how each map's liquid moves and reacts, and what it does to
## each kind of throwable. Purely presentational: nothing here touches timing, hops or scoring.
##
## A map without an entry (or without its pack's art) keeps the shared look: the classic water
## splash, rings and bubbles tinted with its palette (scripts/themes.gd).
##
## Art per map, in art/biomes/<map>/ (see the pack prompts for sizes and layouts):
##   liq_<map>_surface, liq_<map>_floaters, amb_<map>_1..4, fx_<map>_splash, _mark, _ring,
##   _perfect_ring, _drops, _trail, _fly, _launch, _perfect, _perfect_bits, _slip_bits, _sink,
##   _sink_bits, _react_rock/gem/food/toy, coat_<map>. The background and creatures keep their
##   usual folders (art/backgrounds, art/obstacles).

const Art := preload("res://scripts/art.gd")

## Every throwable belongs to one material class; each map's liquid treats each class differently
const MATERIAL := {
	"stone_classic": "rock", "stone_pebble_small": "rock", "stone_heavy": "rock",
	"obj_crystal_shard": "gem", "obj_golden_stone": "gem", "stone_heart": "gem",
	"obj_pancake": "food", "obj_cookie": "food", "obj_pizza_slice": "food",
	"obj_frisbee": "toy", "obj_rubber_duck_flat": "toy", "obj_vinyl": "toy",
}

## Liquid motion and reactions.
##   wave_speed / wave_len   multiply the surface wave's speed and wave length (water.gdshader)
##   tex_speed               how fast the liquid's own texture drifts (world px/s)
##   splash_k                size of the splash strip compared with the classic splash
##   drops                   [count k, speed k, gravity, lifetime]: heavy liquids throw fewer, slower drops
##   float_up                drops rise instead of falling (weightless liquids)
##   mark_time               seconds a skip mark stays on the surface; mark_cool = color it fades through
##   ring_flat               how flat the rings lie on the surface (height / width)
##   floater_gap             world px between drifting floaters; floater_drift px/s (negative = left)
##   mid_haze                [color, amount] pushes the shore layer back so creatures stand out
##   ambient                 moving background props, see biome_fx.gd
##   squirt_col              color of the skip squirt's drops (default: the theme's splash, lighter)
##   floater_cells           which cells of liq_<map>_floaters may drift by (only liquid-like ones)
##   floater_scale / _alpha  their size and opacity; bubble_life = seconds before a bubble pops;
##                           all_bubbles = every cell is a bubble that pops (v2 sheets)
##   use_sky / sky_gradient  switch off the pack's sky art and use a plain gradient instead
##   slip                    EARLY / LATE answer: puffs (slip_bits) and drops thrown forward (EARLY) or back
##                           (LATE): lean = sideways share, rise = upward share, speed, gravity, spread
##   use_<art>               false switches off one piece of pack art (surface, mark, splash, sink,
##                           floaters...) that does not read as liquid; the shared shape is used
##   sink_slow               the sinking throwable goes down slower and shallower in a thick liquid
##   react                   per material class, what each touch of the liquid does to the throwable:
##     coat      overlay (coat_<map>) added per skip, up to coat_max
##     tint      color mixed in per skip, up to tint_max; glow makes it pulse like something hot
##     melt      squash per skip (soft things droop), up to melt_max
##     bits      reaction particles per skip (fx_<map>_react_<class>)
##     sink_*    the same, reached while it sinks
const PROFILES := {
	"lava_volcano": {
		# The skip squirt's drops: the liquid's own color, picked to read against it
		"squirt_col": Color("#ffb45e"),
		# Heavy molten blobs lurch out in an arc and drop back fast, with a puff of heat
		"slip": {"puffs": 3, "drops": 5, "lean": 0.9, "rise": 1.0, "speed": [170.0, 300.0], "gravity": 1800.0,
			"spread": 25.0, "life": 0.6},
		"wave_speed": 0.45, "wave_len": 1.8, "wave_amp": 0.9, "tex_speed": 3.5,
		"splash_k": 1.05,
		"drops": [0.45, 0.7, 2100.0, 0.55],
		"float_up": false,
		"mark_time": 2.2, "mark_cool": Color("#5a3d48"),
		"ring_flat": 0.26,
		# Small, soft bubbles swell and pop all over the surface, never big enough to hide the line
		"floater_gap": [70.0, 170.0], "floater_drift": -9.0,
		"floater_scale": [0.42, 0.55], "floater_alpha": 0.8, "bubble_life": [0.5, 1.6],
		# Pack 15 v2 (regenerated): the floaters sheet is four lava bubbles, all of them pop
		"all_bubbles": true,
		"sink_slow": 1.7,
		# Heat haze over the shore layer, so creatures in front of the basalt read clearly
		"mid_haze": [Color("#f2a57c"), 0.3],
		# Moving background props (amb_<map>_<n>). mode: rise (smoke), toss (bombs from a crater),
		# spurt (fountain at the liquid's far edge), drift (embers). "at" = points of the layer's art (px)
		"ambient": [
			# (No rising smoke yet: the far art has its smoke column painted in, and moving puffs
			# would slide through it. Back once bg_lava_volcano_far v2, without smoke, arrives)
			# "mark_at": with landmark art (art pack 30) the bombs come from the volcano landmarks' craters
			{"n": 2, "layer": "far", "mode": "toss", "at": [[392, 440], [957, 548]], "every": [4.0, 7.5],
				"mark_at": [{"mark": 1, "at": [[430, 295], [470, 295]]}, {"mark": 2, "at": [[260, 408], [495, 462]]}],
				"scale": 0.07, "life": 1.9, "height": 170.0, "dist": [-170.0, 170.0]},
			{"n": 3, "layer": "mid", "mode": "spurt", "every": [3.0, 6.0], "scale": 0.3, "life": 1.3},
			{"n": 4, "layer": "far", "mode": "drift", "every": [0.5, 1.0], "scale": 0.06, "life": 6.0, "rise": 320.0},
		],
		"react": {
			"rock": {"coat": 0.24, "coat_max": 0.8, "tint": Color("#ff9e6e"), "tint_step": 0.1, "tint_max": 0.35,
				"glow": 1.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 1.0, "sink_tint": 0.55, "sink_melt": 0.0},
			"gem": {"coat": 0.1, "coat_max": 0.35, "tint": Color("#fff2c8"), "tint_step": 0.16, "tint_max": 0.55,
				"glow": 1.4, "melt": 0.015, "melt_max": 0.06, "bits": 3,
				"sink_coat": 0.5, "sink_tint": 0.8, "sink_melt": 0.12},
			"food": {"coat": 0.08, "coat_max": 0.3, "tint": Color("#3d2a33"), "tint_step": 0.14, "tint_max": 0.6,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 4,
				"sink_coat": 0.6, "sink_tint": 0.85, "sink_melt": 0.0},
			"toy": {"coat": 0.06, "coat_max": 0.25, "tint": Color("#ffcf9a"), "tint_step": 0.08, "tint_max": 0.3,
				"glow": 0.3, "melt": 0.06, "melt_max": 0.3, "bits": 3,
				"sink_coat": 0.4, "sink_tint": 0.5, "sink_melt": 0.55},
		},
	},
	"frozen_lake": {
		# A skid: a low, fast spray of icy water and frost skims along the surface
		"slip": {"puffs": 4, "drops": 8, "lean": 1.0, "rise": 0.35, "speed": [240.0, 420.0], "gravity": 900.0,
			"spread": 14.0, "life": 0.5},
		# Cold, calm water: slow small waves, crisp drops, frost on everything it touches
		"wave_speed": 0.6, "wave_len": 1.3, "wave_amp": 0.6, "tex_speed": 4.0,
		"splash_k": 1.0,
		"drops": [0.9, 1.0, 1500.0, 0.6],
		"float_up": false,
		"mark_time": 1.6, "mark_cool": Color("#d9ecf5"),
		"ring_flat": 0.3,
		"floater_gap": [220.0, 420.0], "floater_drift": -6.0,
		"sink_slow": 1.15,
		# Pack 16 v2: open-water surface, mark and sink (the first ones were ice sheets); the floaters
		# are four small cold-water bubbles that swell and pop
		"all_bubbles": true, "floater_scale": [0.4, 0.5], "floater_alpha": 0.7, "bubble_life": [0.8, 2.2],
		"ambient": [
			{"n": 1, "layer": "far", "mode": "fall", "every": [0.25, 0.5], "scale": [0.035, 0.08], "life": 9.0},
			# No aurora, mist or owl passing by: the sky art has its aurora painted in, and anything
			# moving across it would slide over the painted one
		],
		"react": {
			"rock": {"coat": 0.2, "coat_max": 0.75, "tint": Color("#e3f4ff"), "tint_step": 0.08, "tint_max": 0.3,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 1.0, "sink_tint": 0.5, "sink_melt": 0.0},
			"gem": {"coat": 0.14, "coat_max": 0.55, "tint": Color("#c4efff"), "tint_step": 0.12, "tint_max": 0.5,
				"glow": 0.4, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.8, "sink_tint": 0.7, "sink_melt": 0.0},
			"food": {"coat": 0.25, "coat_max": 0.9, "tint": Color("#eaf7ff"), "tint_step": 0.12, "tint_max": 0.5,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 1.0, "sink_tint": 0.7, "sink_melt": 0.0},
			"toy": {"coat": 0.15, "coat_max": 0.55, "tint": Color("#d4eaff"), "tint_step": 0.08, "tint_max": 0.3,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.8, "sink_tint": 0.45, "sink_melt": 0.0},
		},
	},
	"candy_land": {
		# The skip squirt's drops: the liquid's own color, picked to read against it
		"squirt_col": Color("#ffd3e2"),
		# Sticky: a few syrup drops stretch up slowly and sag back
		"slip": {"puffs": 3, "drops": 4, "lean": 0.35, "rise": 1.0, "speed": [80.0, 160.0], "gravity": 500.0,
			"spread": 30.0, "life": 0.8},
		# Thick pink syrup: lazy waves, sticky drops that fall back fast, glaze on everything
		"wave_speed": 0.55, "wave_len": 1.5, "wave_amp": 0.8, "tex_speed": 5.0,
		"splash_k": 1.1,
		"drops": [0.7, 0.85, 1800.0, 0.6],
		"float_up": false,
		"mark_time": 1.6, "mark_cool": Color("#f7b6c8"),
		"ring_flat": 0.3,
		# Pack 17 v2: a clean syrup surface strip and four small syrup bubbles that swell and pop
		"all_bubbles": true, "floater_scale": [0.4, 0.5], "floater_alpha": 0.75, "bubble_life": [0.9, 2.4],
		"floater_gap": [220.0, 420.0], "floater_drift": -7.0,
		"sink_slow": 1.4,
		"ambient": [
			# Nothing drifts through the sky: its clouds and candy sun are painted in, so a moving
			# balloon or cloud would slide over them
		],
		"react": {
			"rock": {"coat": 0.2, "coat_max": 0.7, "tint": Color("#ffb3cf"), "tint_step": 0.1, "tint_max": 0.35,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 1.0, "sink_tint": 0.6, "sink_melt": 0.0},
			"gem": {"coat": 0.1, "coat_max": 0.4, "tint": Color("#ff9ed8"), "tint_step": 0.15, "tint_max": 0.55,
				"glow": 0.3, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.6, "sink_tint": 0.8, "sink_melt": 0.0},
			"food": {"coat": 0.25, "coat_max": 0.9, "tint": Color("#fff0f6"), "tint_step": 0.1, "tint_max": 0.3,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 4,
				"sink_coat": 1.0, "sink_tint": 0.5, "sink_melt": 0.0},
			"toy": {"coat": 0.2, "coat_max": 0.7, "tint": Color("#ffc0dd"), "tint_step": 0.1, "tint_max": 0.4,
				"glow": 0.0, "melt": 0.02, "melt_max": 0.08, "bits": 3,
				"sink_coat": 1.0, "sink_tint": 0.6, "sink_melt": 0.15},
		},
	},
	"chocolate_factory": {
		# The skip squirt's drops: the liquid's own color, picked to read against it
		"squirt_col": Color("#8a5640"),
		# A thick plop: chocolate gloops up short and falls back heavily
		"slip": {"puffs": 3, "drops": 4, "lean": 0.6, "rise": 1.0, "speed": [110.0, 200.0], "gravity": 2000.0,
			"spread": 22.0, "life": 0.55},
		# Warm melted chocolate: heavy slow swells, few thick drops, everything comes out dipped
		"wave_speed": 0.5, "wave_len": 1.7, "wave_amp": 0.85, "tex_speed": 4.0,
		"splash_k": 1.05,
		"drops": [0.6, 0.8, 1900.0, 0.6],
		"float_up": false,
		"mark_time": 1.8, "mark_cool": Color("#6b4232"),
		"ring_flat": 0.28,
		# Pack 18 v2: four small melted chocolate bubbles that swell and pop (no floating sweets)
		"all_bubbles": true, "floater_scale": [0.4, 0.5], "floater_alpha": 0.8, "bubble_life": [1.0, 2.6],
		"floater_gap": [240.0, 460.0], "floater_drift": -8.0,
		"sink_slow": 1.5,
		"ambient": [
			# (No rising steam yet: the far art has its steam clouds painted in above the chimneys.
			# Back once bg_chocolate_factory_far v2, without steam, arrives)
			{"n": 1, "layer": "mid", "mode": "spin", "at": [[710, 285]], "every": [999.0, 999.0], "scale": 0.2, "speed": 0.5},
			{"n": 3, "layer": "far", "mode": "cross", "every": [5.0, 9.0], "scale": 0.11, "life": 14.0,
				"y_art": 585.0},
		],
		"react": {
			"rock": {"coat": 0.25, "coat_max": 0.8, "tint": Color("#5a3626"), "tint_step": 0.1, "tint_max": 0.45,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 1.0, "sink_tint": 0.6, "sink_melt": 0.0},
			"gem": {"coat": 0.15, "coat_max": 0.6, "tint": Color("#8a5a3c"), "tint_step": 0.12, "tint_max": 0.5,
				"glow": 0.2, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.9, "sink_tint": 0.7, "sink_melt": 0.0},
			"food": {"coat": 0.3, "coat_max": 1.0, "tint": Color("#4a2b1f"), "tint_step": 0.14, "tint_max": 0.6,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 4,
				"sink_coat": 1.0, "sink_tint": 0.8, "sink_melt": 0.0},
			"toy": {"coat": 0.25, "coat_max": 0.9, "tint": Color("#6b4232"), "tint_step": 0.1, "tint_max": 0.5,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 1.0, "sink_tint": 0.7, "sink_melt": 0.0},
		},
	},
	"space": {
		# Art pack 30: the planets rise from behind the distant hills
		"marks_behind": ["far"],
		# The skip squirt's drops: the liquid's own color, picked to read against it
		"squirt_col": Color("#e0c8ff"),
		# Weightless: the stone pushes off the goo and glowing drops float up and away slowly
		"slip": {"puffs": 3, "drops": 5, "lean": 0.6, "rise": 0.8, "speed": [90.0, 170.0], "gravity": 120.0,
			"spread": 30.0, "life": 0.9},
		# Nebula goo: slow, wide, dreamy waves; drops drift up instead of falling
		"wave_speed": 0.5, "wave_len": 1.6, "wave_amp": 0.7, "tex_speed": 3.0,
		"splash_k": 1.0,
		"drops": [0.7, 0.6, 250.0, 1.1],
		"float_up": true,
		"mark_time": 2.0, "mark_cool": Color("#a58bbd"),
		"ring_flat": 0.3,
		# Pack 19: four small goo bubbles that swell and pop
		"all_bubbles": true, "floater_scale": [0.4, 0.5], "floater_alpha": 0.75, "bubble_life": [1.0, 2.6],
		"floater_gap": [220.0, 420.0], "floater_drift": -5.0,
		"sink_slow": 1.4,
		"ambient": [
			# Stars twinkle in place; a comet, the satellite and the UFO pass low over the far planets
			# (never a drifting cloud over the painted sky)
			{"n": 3, "layer": "far", "mode": "twinkle", "every": [0.8, 1.6], "scale": [0.03, 0.06], "y": [-520.0, -330.0], "life": 1.6},
			{"n": 1, "layer": "far", "mode": "cross", "every": [9.0, 15.0], "scale": 0.1, "life": 7.0, "y": [-420.0, -330.0]},
			{"n": 2, "layer": "far", "mode": "cross", "every": [14.0, 22.0], "scale": 0.1, "life": 22.0, "y": [-380.0, -300.0], "bob": 4.0},
			{"n": 4, "layer": "far", "mode": "cross", "every": [18.0, 30.0], "scale": 0.09, "life": 6.0, "y": [-300.0, -240.0], "bob": 3.0},
		],
		"react": {
			"rock": {"coat": 0.15, "coat_max": 0.5, "tint": Color("#c9b3ff"), "tint_step": 0.08, "tint_max": 0.25,
				"glow": 0.6, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.70, "sink_tint": 0.45, "sink_melt": 0.0},
			"gem": {"coat": 0.1, "coat_max": 0.4, "tint": Color("#e0d4ff"), "tint_step": 0.12, "tint_max": 0.4,
				"glow": 1.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.60, "sink_tint": 0.60, "sink_melt": 0.0},
			"food": {"coat": 0.15, "coat_max": 0.5, "tint": Color("#b9a3e8"), "tint_step": 0.1, "tint_max": 0.3,
				"glow": 0.3, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.70, "sink_tint": 0.50, "sink_melt": 0.0},
			"toy": {"coat": 0.15, "coat_max": 0.5, "tint": Color("#c9b3ff"), "tint_step": 0.08, "tint_max": 0.25,
				"glow": 0.4, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.70, "sink_tint": 0.45, "sink_melt": 0.0},
		},
	},
	"swamp": {
		# The skip squirt's drops: the liquid's own color, picked to read against it
		"squirt_col": Color("#b9cf9a"),
		# A heavy bog plop: a dull glug and a few murky drops that drop back fast
		"slip": {"puffs": 3, "drops": 4, "lean": 0.5, "rise": 0.9, "speed": [110.0, 200.0], "gravity": 1700.0,
			"spread": 24.0, "life": 0.55},
		# Thick bog water: slow heavy swells, murky drops
		"wave_speed": 0.5, "wave_len": 1.6, "wave_amp": 0.75, "tex_speed": 3.0,
		"splash_k": 1.0,
		"drops": [0.7, 0.8, 1800.0, 0.6],
		"float_up": false,
		"mark_time": 2.0, "mark_cool": Color("#5d6b45"),
		"ring_flat": 0.28,
		# Pack 20: four small bog bubbles that swell and pop
		"all_bubbles": true, "floater_scale": [0.4, 0.5], "floater_alpha": 0.75, "bubble_life": [1.0, 2.6],
		"floater_gap": [200.0, 400.0], "floater_drift": -4.0,
		"sink_slow": 1.4,
		"ambient": [
			# Fireflies glow over the bank. (No drifting mist or gas clouds: the far art has its fog
			# painted in, and anything cloud-like moving across it would slide through it)
			{"n": 1, "layer": "mid", "mode": "drift", "every": [0.9, 1.8], "scale": 0.035, "life": 7.0, "rise": 160.0},
		],
		"react": {
			"rock": {"coat": 0.2, "coat_max": 0.6, "tint": Color("#6f7d4e"), "tint_step": 0.1, "tint_max": 0.35,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.80, "sink_tint": 0.55, "sink_melt": 0.0},
			"gem": {"coat": 0.12, "coat_max": 0.45, "tint": Color("#8fa56a"), "tint_step": 0.12, "tint_max": 0.4,
				"glow": 0.3, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.65, "sink_tint": 0.60, "sink_melt": 0.0},
			"food": {"coat": 0.22, "coat_max": 0.7, "tint": Color("#5d6b45"), "tint_step": 0.12, "tint_max": 0.45,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.90, "sink_tint": 0.65, "sink_melt": 0.0},
			"toy": {"coat": 0.18, "coat_max": 0.6, "tint": Color("#6f7d4e"), "tint_step": 0.1, "tint_max": 0.35,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.80, "sink_tint": 0.55, "sink_melt": 0.0},
		},
	},
	"tropical_beach": {
		# A bright sea spray: foam and drops fly up and sparkle
		"slip": {"puffs": 3, "drops": 7, "lean": 0.8, "rise": 0.8, "speed": [200.0, 360.0], "gravity": 1300.0,
			"spread": 22.0, "life": 0.55},
		# Clear warm sea: lively waves and lots of light drops
		"wave_speed": 0.9, "wave_len": 1.1, "wave_amp": 0.9, "tex_speed": 6.0,
		"splash_k": 1.05,
		"drops": [1.1, 1.05, 1500.0, 0.6],
		"float_up": false,
		"mark_time": 1.3, "mark_cool": Color("#e8fbf6"),
		"ring_flat": 0.32,
		# Pack 21: four small foam bubbles that swell and pop
		"all_bubbles": true, "floater_scale": [0.4, 0.5], "floater_alpha": 0.7, "bubble_life": [0.8, 2.0],
		"floater_gap": [220.0, 420.0], "floater_drift": -8.0,
		"sink_slow": 1.0,
		"ambient": [
			# Sun glints twinkle on the far sea; now and then a seagull flies by over it
			{"n": 4, "layer": "far", "mode": "twinkle", "every": [0.7, 1.4], "scale": [0.03, 0.055], "y": [-140.0, -40.0], "life": 1.2},
			{"n": 1, "layer": "far", "mode": "cross", "every": [8.0, 14.0], "scale": 0.08, "life": 12.0, "y": [-330.0, -230.0], "bob": 6.0},
		],
		"react": {
			"rock": {"coat": 0.12, "coat_max": 0.4, "tint": Color("#d8fff6"), "tint_step": 0.06, "tint_max": 0.2,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.60, "sink_tint": 0.40, "sink_melt": 0.0},
			"gem": {"coat": 0.1, "coat_max": 0.35, "tint": Color("#c8fff4"), "tint_step": 0.1, "tint_max": 0.3,
				"glow": 0.3, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.55, "sink_tint": 0.50, "sink_melt": 0.0},
			"food": {"coat": 0.15, "coat_max": 0.5, "tint": Color("#e8fbf6"), "tint_step": 0.08, "tint_max": 0.25,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.70, "sink_tint": 0.45, "sink_melt": 0.0},
			"toy": {"coat": 0.12, "coat_max": 0.4, "tint": Color("#d8fff6"), "tint_step": 0.06, "tint_max": 0.2,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.60, "sink_tint": 0.40, "sink_melt": 0.0},
		},
	},
	"lake_morning": {
		# The quality bar: a clean light splash, drops thrown along the skip
		"slip": {"puffs": 3, "drops": 6, "lean": 0.8, "rise": 0.7, "speed": [180.0, 320.0], "gravity": 1400.0,
			"spread": 20.0, "life": 0.5},
		# Calm clear lake water
		"wave_speed": 0.75, "wave_len": 1.2, "wave_amp": 0.7, "tex_speed": 4.5,
		"splash_k": 1.0,
		"drops": [1.0, 1.0, 1500.0, 0.6],
		"float_up": false,
		"mark_time": 1.4, "mark_cool": Color("#e6f4f2"),
		"ring_flat": 0.3,
		# Pack 22: four small water bubbles that swell and pop
		"all_bubbles": true, "floater_scale": [0.4, 0.5], "floater_alpha": 0.65, "bubble_life": [0.8, 2.2],
		"floater_gap": [240.0, 460.0], "floater_drift": -6.0,
		"sink_slow": 1.0,
		"ambient": [
			# Swallows fly by over the far forest; a leaf drifts down now and then
			{"n": 1, "layer": "far", "mode": "cross", "every": [7.0, 13.0], "scale": 0.06, "life": 9.0, "y": [-360.0, -250.0], "bob": 8.0},
			{"n": 3, "layer": "mid", "mode": "fall", "every": [5.0, 9.0], "scale": [0.04, 0.06], "life": 10.0},
		],
		"react": {
			"rock": {"coat": 0.1, "coat_max": 0.35, "tint": Color("#e6f4f2"), "tint_step": 0.05, "tint_max": 0.15,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.55, "sink_tint": 0.35, "sink_melt": 0.0},
			"gem": {"coat": 0.08, "coat_max": 0.3, "tint": Color("#dff3ff"), "tint_step": 0.08, "tint_max": 0.25,
				"glow": 0.2, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.50, "sink_tint": 0.45, "sink_melt": 0.0},
			"food": {"coat": 0.15, "coat_max": 0.5, "tint": Color("#e6f4f2"), "tint_step": 0.08, "tint_max": 0.25,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.70, "sink_tint": 0.45, "sink_melt": 0.0},
			"toy": {"coat": 0.1, "coat_max": 0.35, "tint": Color("#e6f4f2"), "tint_step": 0.05, "tint_max": 0.15,
				"glow": 0.0, "melt": 0.0, "melt_max": 0.0, "bits": 3,
				"sink_coat": 0.55, "sink_tint": 0.35, "sink_melt": 0.0},
		},
	},
}


## Pack 31: the map's liquid on the throwable (presentation only, the same for every throwable
## and every mastery look; the art is masked to the silhouette in shaders/underwater.gdshader).
## Art in art/biomes/<map>/: wet_<map>_rim (512x96 strip), wet_<map>_drip (4 frames of 256x256),
## sink_<map>_cover (512x512 tile). Until the art arrives a plain placeholder in "col" is used.
##   col          the liquid's color (placeholder art and nothing else)
##   rim          how strongly the wet rim shows right after a touch (it dries to dry_to in the air)
##   drip         chance that a touch leaves a drip hanging; float_up = the loose drop rises (space)
##   sink         the takeover while it sinks:
##     mode       up (from below), edges (inward from the outline), sweep (left to right), haze (all over)
##     time       seconds to spread fully; max = how much of the texture shows at the end
##     still      0..1: the throwable stiffens (stops turning and swaying), for ice
##     shake      px of a small hot tremble (lava); drift = px/s it floats forward instead of down
##     depth      multiplies how deep it goes; hold = seconds it is held at the surface first
##     string     a syrup string stretches from the surface to it and snaps (candy)
const WET := {
	"lake_morning": {"col": Color("#9fd3d6"), "rim": 0.75, "dry_to": 0.45, "drip": 0.6,
		"sink": {"mode": "up", "time": 1.3, "max": 0.5}},
	"tropical_beach": {"col": Color("#f2fbf6"), "rim": 0.85, "dry_to": 0.5, "drip": 0.6,
		"sink": {"mode": "sweep", "time": 0.8, "max": 0.75}},
	"swamp": {"col": Color("#8fa97a"), "rim": 0.85, "dry_to": 0.55, "drip": 0.7,
		"sink": {"mode": "up", "time": 1.7, "max": 0.85, "depth": 0.85}},
	"frozen_lake": {"col": Color("#e3f4ff"), "rim": 0.85, "dry_to": 0.6, "drip": 0.5,
		"sink": {"mode": "edges", "time": 1.0, "max": 0.85, "still": 1.0}},
	"candy_land": {"col": Color("#f48fb1"), "rim": 0.85, "dry_to": 0.55, "drip": 0.7,
		"sink": {"mode": "up", "time": 1.5, "max": 0.8, "hold": 0.45, "string": true}},
	"chocolate_factory": {"col": Color("#8e594e"), "rim": 0.8, "dry_to": 0.5, "drip": 0.6,
		"sink": {"mode": "up", "time": 2.0, "max": 0.9, "depth": 0.8}},
	"lava_volcano": {"col": Color("#ff8a3d"), "rim": 0.85, "dry_to": 0.5, "drip": 0.6,
		"sink": {"mode": "up", "time": 1.1, "max": 0.85, "shake": 1.6}},
	"space": {"col": Color("#7d63a0"), "rim": 0.8, "dry_to": 0.5, "drip": 0.6, "float_up": true,
		"sink": {"mode": "haze", "time": 1.5, "max": 0.7, "drift": 38.0, "depth": 0.5}},
}

const COVER_MODES := {"up": 0, "edges": 1, "sweep": 2, "haze": 3}


static func wet(theme_id: String) -> Dictionary:
	return WET.get(theme_id, {})


static var _placeholders: Dictionary = {}

## The map's pack 31 art, or a plain placeholder in its color until that art arrives:
## {"rim": Texture2D, "drip": Texture2D, "cover": Texture2D}
static func wet_art(theme_id: String) -> Dictionary:
	var cfg := wet(theme_id)
	if cfg.is_empty():
		return {}
	var out := {
		"rim": Art.tex("wet_%s_rim" % theme_id),
		"drip": Art.tex("wet_%s_drip" % theme_id),
		"cover": Art.tex("sink_%s_cover" % theme_id),
	}
	var col: Color = cfg["col"]
	if out["rim"] == null:
		out["rim"] = _placeholder("rim", theme_id, col)
	if out["drip"] == null:
		out["drip"] = _placeholder("drip", theme_id, col)
	if out["cover"] == null:
		# The old faint coat pattern in the liquid's color stands in for the takeover
		out["cover"] = Art.tex("coat_" + theme_id)
	return out


## Plain shapes in one color, only while a map's pack 31 art is missing
static func _placeholder(kind: String, theme_id: String, col: Color) -> Texture2D:
	var key := kind + theme_id
	if _placeholders.has(key):
		return _placeholders[key]
	var img: Image
	var edge := col.darkened(0.3)
	var hi := col.lightened(0.4)
	if kind == "rim":
		img = Image.create(512, 96, false, Image.FORMAT_RGBA8)
		for x in 512:
			var top := 96 - int(28.0 + 5.0 * sin(x * 0.045) + 3.0 * sin(x * 0.11))
			for y in range(maxi(0, top - 3), 96):
				var c := col
				if y < top:
					c = edge
				elif y < top + 4:
					c = hi
				img.set_pixel(x, y, c)
	else:
		img = Image.create(1024, 256, false, Image.FORMAT_RGBA8)
		# Bead, swell, neck, loose drop: [centre y, radius] per frame; frames 1-3 hang from the top
		var shapes := [[10.0, 13.0], [26.0, 17.0], [52.0, 18.0], [128.0, 16.0]]
		for f in 4:
			var cy: float = shapes[f][0]
			var r: float = shapes[f][1]
			for x in range(128 - 24, 128 + 24):
				for y in range(0, 100 if f < 3 else 160):
					var d := Vector2(x - 128, y - cy).length()
					var neck := f < 3 and y < cy and absf(x - 128) < r * (0.35 + 0.65 * y / maxf(cy, 1.0))
					if d <= r or neck:
						var c := col
						if d > r - 3.0 and not neck:
							c = edge
						elif Vector2(x - 128 + r * 0.35, y - cy + r * 0.35).length() < r * 0.3:
							c = hi
						img.set_pixel(f * 256 + x, y, c)
	var t := ImageTexture.create_from_image(img)
	_placeholders[key] = t
	return t


static func profile(theme_id: String) -> Dictionary:
	return PROFILES.get(theme_id, {})


static func material_of(throwable_id: String) -> String:
	return MATERIAL.get(throwable_id, "rock")
