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
##   sink_slow               the sinking throwable goes down slower and shallower in a thick liquid
##   react                   per material class, what each touch of the liquid does to the throwable:
##     coat      overlay (coat_<map>) added per skip, up to coat_max
##     tint      color mixed in per skip, up to tint_max; glow makes it pulse like something hot
##     melt      squash per skip (soft things droop), up to melt_max
##     bits      reaction particles per skip (fx_<map>_react_<class>)
##     sink_*    the same, reached while it sinks
const PROFILES := {
	"lava_volcano": {
		"wave_speed": 0.45, "wave_len": 1.8, "wave_amp": 0.9, "tex_speed": 3.5,
		"splash_k": 1.05,
		"drops": [0.45, 0.7, 2100.0, 0.55],
		"float_up": false,
		"mark_time": 2.2, "mark_cool": Color("#5a3d48"),
		"ring_flat": 0.26,
		"floater_gap": [260.0, 520.0], "floater_drift": -9.0,
		"bubble_cell": 2,
		"sink_slow": 1.7,
		# Heat haze over the shore layer, so creatures in front of the basalt read clearly
		"mid_haze": [Color("#f2a57c"), 0.3],
		# Moving background props (amb_<map>_<n>). mode: rise (smoke), toss (bombs from a crater),
		# spurt (fountain at the liquid's far edge), drift (embers). "at" = points of the layer's art (px)
		"ambient": [
			{"n": 1, "layer": "far", "mode": "rise", "at": [[392, 432]], "every": [1.1, 1.8],
				"scale": [0.07, 0.3], "life": 5.0, "rise": 230.0, "drift": 70.0},
			{"n": 2, "layer": "far", "mode": "toss", "at": [[392, 440], [957, 548]], "every": [4.0, 7.5],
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
}


static func profile(theme_id: String) -> Dictionary:
	return PROFILES.get(theme_id, {})


static func material_of(throwable_id: String) -> String:
	return MATERIAL.get(throwable_id, "rock")
