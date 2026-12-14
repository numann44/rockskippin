extends RefCounted
## Things the player can throw. Art: art/throwables/<id>.png (side view) and
## <id>_spin.png (8-frame spin strip). If art is missing a placeholder is drawn in code.
##
## Gameplay is identical for every throwable: hop times, the PERFECT window, scoring and the
## adaptive system never look at anything here. What differs is purely presentational, the
## "feel" of each one: how its arc looks between the same contact times, squash and stretch,
## spin, wobble, splash and ripples, particles, camera shake, sounds and how it sinks.
##
## Optional art per throwable (art pack 8; each replaces a code-driven fallback):
##   <id>_squash, <id>_stretch, <id>_happy (512x512), <id>_sink (2048x512, 4 frames)
## Optional sounds per throwable: audio/throwables/<id>_{throw,skip,perfect,sink}.wav
##
## "price" is the gold it costs to unlock (scripts/gold.gd; 0 = owned from the start). The list is
## in price order, so the menu goes from the cheapest to the hardest to get. Prices come in a few
## close bands (not a ladder): a pricier stone is not a "better" one, the player picks by taste.
## A throwable with a "dia" key is diamond-only: UNLOCK shows the diamond and that many diamonds
## buy it (never gold; "price" is then unused and may stay 0).

static func all() -> Array:
	return [
		{"id": "stone_classic", "price": 0, "name": "Classic Stone", "rx": 22.0, "ry": 9.5, "color": Color("#8d929c"), "detail": Color("#c4c8cf"), "wobble": 0.10},
		{"id": "stone_pebble_small", "price": 500, "name": "Tiny Pebble", "rx": 14.0, "ry": 8.0, "color": Color("#b0a493"), "detail": Color("#e3d8c6"), "wobble": 0.06},
		{"id": "obj_pancake", "price": 2000, "name": "Pancake", "rx": 26.0, "ry": 8.0, "color": Color("#e8b064"), "detail": Color("#fff1a8"), "wobble": 0.04},
		{"id": "stone_heart", "price": 5000, "name": "Heart Stone", "rx": 21.0, "ry": 10.0, "color": Color("#f28fb0"), "detail": Color("#ffd1e0"), "wobble": 0.14},
		{"id": "obj_cookie", "price": 5000, "name": "Cookie", "rx": 20.0, "ry": 7.5, "color": Color("#c98a4b"), "detail": Color("#4a2c17"), "wobble": 0.08},
		{"id": "obj_pizza_slice", "price": 5000, "name": "Pizza Slice", "rx": 25.0, "ry": 7.0, "color": Color("#f4a259"), "detail": Color("#d62828"), "wobble": 0.12},
		{"id": "stone_heavy", "price": 7000, "name": "Grumpy Rock", "rx": 30.0, "ry": 13.0, "color": Color("#6d6a75"), "detail": Color("#9a97a3"), "wobble": 0.18},
		{"id": "obj_frisbee", "price": 7000, "name": "Frisbee", "rx": 27.0, "ry": 6.0, "color": Color("#4cc9f0"), "detail": Color("#ffffff"), "wobble": 0.0},
		{"id": "obj_rubber_duck_flat", "price": 7000, "name": "Squashed Duck", "rx": 24.0, "ry": 11.0, "color": Color("#ffd60a"), "detail": Color("#ff8c00"), "wobble": 0.15},
		{"id": "obj_vinyl", "price": 7000, "name": "Vinyl Record", "rx": 28.0, "ry": 4.5, "color": Color("#23232b"), "detail": Color("#e63946"), "wobble": 0.0},
		{"id": "obj_crystal_shard", "price": 7000, "name": "Crystal Shard", "rx": 22.0, "ry": 8.0, "color": Color("#7ae7ff"), "detail": Color("#ffffff"), "wobble": 0.2},
		{"id": "obj_golden_stone", "price": 10000, "name": "Golden Stone", "rx": 22.0, "ry": 9.5, "color": Color("#ffc94a"), "detail": Color("#fff3c4"), "wobble": 0.10},
		# Diamond-only (prices set by the user 2026-12-14): after all the gold ones
		{"id": "obj_seashell", "price": 0, "dia": 25, "name": "Seashell", "rx": 23.0, "ry": 10.0, "color": Color("#e9c9a0"), "detail": Color("#c46a3a"), "wobble": 0.12},
		{"id": "obj_ninja_star", "price": 0, "dia": 50, "name": "Ninja Star", "rx": 24.0, "ry": 8.0, "color": Color("#5a6478"), "detail": Color("#9aa6bb"), "wobble": 0.0},
		{"id": "obj_shield", "price": 0, "dia": 100, "name": "Shield", "rx": 25.0, "ry": 9.5, "color": Color("#b9773c"), "detail": Color("#6d7280"), "wobble": 0.05},
	]


## Default feel (the Classic Stone is the reference). Every key is presentational only.
const DEFAULT_FEEL := {
	# Visual arc between the SAME takeoff and touchdown: height multiplier and profile
	# exponent (2 = plain parabola, > 2 = floaty flat top, < 2 = pointy, snappy hop)
	"arc": 1.0, "arc_pow": 2.0,
	# Glide down instead of dropping: the way down eases off the top and then sinks steadily, so
	# it reaches the water at the SAME slope as the classic stone's arc (readable touchdown, never
	# a late, steep drop from a floaty top). "arc_pow" then shapes only the way up
	"glide_down": false,
	# Spin strip speed multiplier, how much it pitches along its path, extra end-over-end
	# tumble (rad/s), sideways wobble (rad, Hz)
	"spin": 1.0, "tilt": 1.0, "tumble": 0.0, "wobble": 0.06, "wobble_hz": 2.0,
	# Jelly flop during flight (pancake): vertical scale amplitude and Hz
	"flop": 0.0, "flop_hz": 0.0,
	# Contact squash (x, y scale), spring stiffness and damping for the recovery
	# (low damping = jiggly, high = stiff), stretch along the path while rising fast
	"squash": Vector2(1.35, 0.62), "k": 260.0, "damp": 12.0, "stretch": 0.12,
	# Water: splash and droplet multipliers, ripple size, ring count, thin rings
	"splash": 1.0, "drops": 1.0, "ripple": 1.0, "rings": 2, "thin": false,
	# Camera shake multiplier on contact
	"shake": 1.0,
	# Throw: launch stretch and dust puff size
	"launch": 1.0, "puff": 1.0,
	# Idle bob on the start screen: amplitude multiplier and speed multiplier
	"idle": 1.0, "idle_hz": 1.0, "idle_style": "bob",
	# Air poses (scripts/stone.gd _air_pose): the style of the rise / top / descent / level-out,
	# how much of it shows on a normal skip (a FLY shows all of it), the spin strip speed in a FLY
	# (on top of "spin") and the little flourish right after a PERFECT
	"pose": "skim", "hop_pose": 0.45, "fly_spin": 1.0, "perfect_pose": "nod",
	# Bits that come out only in a FLY ("" = none), every this many seconds
	"fly_air_fx": "", "fly_air_every": 0.0,
	# Trail tint
	"trail": Color(1, 1, 1),
	# Particles: name of an art sheet (512x128, 4 cells), count, fallback color, and
	# whether to use the sparkle shape for the fallback. "" = none.
	"skip_fx": "fx_classic_drops", "skip_n": 3, "skip_col": Color("#e8f6ff"),
	"perfect_fx": "", "perfect_n": 0, "perfect_col": Color("#ffd166"),
	"air_fx": "", "air_every": 0.0, "air_col": Color.WHITE,
	"sparkly": false,
	# How it goes under at the end of a run (see stone.gd)
	"sink": "calm",
	# Size of the splash when it goes under (floating ones barely splash)
	"sink_splash": 1.0,
	# PERFECT streak melody: the PERFECT sound is pitched to these notes (semitones) in turn,
	# one step every "climb" PERFECTs in a row, so a long streak keeps rising slowly. Past the
	# last note it keeps playing a little turn around the top notes instead of sticking on one.
	"melody": [-5, -2, 0, 3, 5, 7], "climb": 3,
	# Music (scripts/music.gd): "key" is the tonic of the tune (semitones from C; Pocket Pier is in
	# G minor) and "chime" the root note of the throwable's PERFECT sound (audio/stones). The PERFECT
	# melody notes above are relative to the tune's tonic and stay in G minor (pentatonic).
	"key": 7, "chime": 2,
}

const FEEL := {
	"stone_classic": {
		"trail": Color("#ffffff"),
	},
	"stone_pebble_small": {
		"pose": "zip", "perfect_pose": "pulse",
		"arc": 0.9, "arc_pow": 1.55, "spin": 1.5, "tilt": 1.2, "wobble": 0.04, "wobble_hz": 4.0,
		"squash": Vector2(1.2, 0.8), "k": 520.0, "damp": 16.0, "stretch": 0.16,
		"splash": 0.6, "drops": 0.6, "ripple": 0.65, "rings": 2,
		"shake": 0.6, "launch": 1.3, "puff": 0.7, "idle": 1.2, "idle_hz": 1.7, "idle_style": "hop",
		"skip_fx": "fx_pebble_drops", "skip_n": 4, "skip_col": Color("#dff3ff"),
		"trail": Color("#d8ecff"), "sink": "plip",
		"melody": [-5, 0, -2, 3, 0, 5, 3, 7], "chime": 2, "climb": 2,
	},
	"stone_heavy": {
		"pose": "lob", "hop_pose": 0.6, "fly_spin": 0.6, "perfect_pose": "nod",
		"arc": 0.74, "arc_pow": 1.7, "spin": 0.6, "tilt": 0.6, "wobble": 0.03, "wobble_hz": 1.2,
		"squash": Vector2(1.15, 0.85), "k": 420.0, "damp": 22.0, "stretch": 0.05,
		"splash": 1.55, "drops": 1.6, "ripple": 1.35, "rings": 3,
		"shake": 1.7, "launch": 0.5, "puff": 1.6, "idle": 0.4, "idle_hz": 0.6, "idle_style": "grump",
		"skip_fx": "fx_rock_bits", "skip_n": 5, "skip_col": Color("#8b8794"),
		"trail": Color("#c9c4d6"), "sink": "plunge",
		"melody": [2, 5, 7, 10, 12, 14], "chime": 9, "climb": 4,
	},
	"stone_heart": {
		"pose": "petal", "perfect_pose": "pulse",
		"arc": 1.06, "arc_pow": 2.2, "spin": 0.85, "wobble": 0.1, "wobble_hz": 1.6,
		"squash": Vector2(1.35, 0.62), "k": 230.0, "damp": 9.0,
		"idle_style": "beat", "idle_hz": 1.1,
		"skip_fx": "", "perfect_fx": "fx_hearts", "perfect_n": 6, "perfect_col": Color("#ff8fb8"),
		"air_fx": "fx_hearts", "air_every": 0.0, "air_col": Color("#ffc2d6"),
		"trail": Color("#ffc2d6"), "sink": "heart",
		"melody": [2, 5, 7, 10, 12, 14], "chime": 9, "climb": 3,
	},
	"obj_pancake": {
		"pose": "flip", "fly_spin": 0.7, "perfect_pose": "jiggle",
		"arc": 1.16, "arc_pow": 2.7, "spin": 0.55, "tilt": 0.7, "wobble": 0.05, "wobble_hz": 1.3,
		"flop": 0.12, "flop_hz": 3.2,
		"squash": Vector2(1.55, 0.45), "k": 150.0, "damp": 5.0, "stretch": 0.18,
		"splash": 0.8, "drops": 0.7, "ripple": 1.15, "rings": 2, "thin": true,
		"shake": 0.6, "idle_style": "jiggle",
		"skip_fx": "fx_syrup", "skip_n": 4, "skip_col": Color("#e89b3c"),
		"trail": Color("#ffe3a8"), "sink": "soggy", "sink_splash": 0.45,
		"melody": [2, 5, 7, 10, 12, 14], "chime": 9, "climb": 4,
	},
	"obj_vinyl": {
		"pose": "record", "fly_spin": 0.55, "perfect_pose": "spin", "fly_air_fx": "fx_notes", "fly_air_every": 0.5,
		"arc": 1.08, "arc_pow": 2.5, "spin": 1.6, "tilt": 0.35, "wobble": 0.0,
		"squash": Vector2(1.18, 0.8), "k": 600.0, "damp": 20.0, "stretch": 0.08,
		"splash": 0.6, "drops": 0.5, "ripple": 1.2, "rings": 3, "thin": true,
		"shake": 0.7, "idle_style": "spin",
		"skip_fx": "", "perfect_fx": "fx_notes", "perfect_n": 4, "perfect_col": Color("#fff3e0"),
		"trail": Color("#ff8a95"), "sink": "slot",
		"melody": [2, 5, 7, 10, 12, 14], "chime": 9, "climb": 3,
	},
	"obj_pizza_slice": {
		"pose": "dart", "perfect_pose": "jiggle",
		"arc": 1.04, "arc_pow": 2.0, "spin": 0.7, "tilt": 0.4, "tumble": 7.5, "wobble": 0.12, "wobble_hz": 3.0,
		"squash": Vector2(1.35, 0.6), "k": 200.0, "damp": 8.0, "stretch": 0.1,
		"splash": 0.9, "idle_style": "wobble",
		"skip_fx": "fx_pizza_bits", "skip_n": 3, "skip_col": Color("#d62828"),
		"perfect_fx": "fx_pizza_bits", "perfect_n": 5, "perfect_col": Color("#ffd166"),
		"trail": Color("#ffd9a0"), "sink": "tumble",
		"melody": [2, 7, 5, 10, 7, 12, 10, 14], "chime": 9, "climb": 2,
	},
	"obj_frisbee": {
		"pose": "hover", "fly_spin": 0.7, "perfect_pose": "lift",
		"arc": 1.16, "arc_pow": 3.6, "glide_down": true, "spin": 1.3, "tilt": 0.25, "wobble": 0.05, "wobble_hz": 1.0,
		"squash": Vector2(1.15, 0.8), "k": 480.0, "damp": 14.0, "stretch": 0.06,
		"splash": 0.55, "drops": 0.5, "ripple": 1.1, "rings": 2, "thin": true,
		"shake": 0.45, "launch": 1.2, "idle": 1.4, "idle_hz": 0.7, "idle_style": "hover",
		"skip_fx": "fx_frisbee_air", "skip_n": 2, "skip_col": Color("#ffffff"),
		"air_fx": "fx_frisbee_air", "air_every": 0.16, "air_col": Color("#e8fbff"),
		"trail": Color("#bff0ff"), "sink": "flutter", "sink_splash": 0.45,
		"melody": [0, 3, 5, 7, 10, 12], "chime": 7, "climb": 3,
	},
	"obj_cookie": {
		"pose": "roll", "fly_spin": 0.6, "perfect_pose": "nod",
		"arc": 1.0, "arc_pow": 2.0, "spin": 0.9, "wobble": 0.07,
		"squash": Vector2(1.25, 0.72), "k": 340.0, "damp": 15.0,
		"splash": 0.85, "idle_style": "bob",
		"skip_fx": "fx_crumbs", "skip_n": 6, "skip_col": Color("#c98a4b"),
		"perfect_fx": "fx_crumbs", "perfect_n": 4, "perfect_col": Color("#4a2c17"),
		"trail": Color("#f0d2a8"), "sink": "soggy_split", "sink_splash": 0.45,
		"melody": [-5, -2, 0, 3, 5, 7], "chime": 2, "climb": 3,
	},
	"obj_rubber_duck_flat": {
		"pose": "paddle", "fly_spin": 0.7, "perfect_pose": "jiggle",
		"arc": 1.1, "arc_pow": 2.0, "spin": 0.6, "tilt": 0.6, "wobble": 0.14, "wobble_hz": 2.2,
		"squash": Vector2(1.6, 0.4), "k": 300.0, "damp": 6.5, "stretch": 0.2,
		"splash": 0.9, "ripple": 1.0, "launch": 1.3, "idle_style": "squish",
		"skip_fx": "fx_duck_bubbles", "skip_n": 3, "skip_col": Color("#e6f9ff"),
		"trail": Color("#fff2a0"), "sink": "deflate", "sink_splash": 0.45,
		"melody": [-5, 0, -2, 3, 0, 5, 3, 7], "chime": 2, "climb": 2,
	},
	"obj_crystal_shard": {
		"pose": "shard", "fly_spin": 0.5, "perfect_pose": "glint",
		"arc": 1.05, "arc_pow": 2.1, "spin": 1.2, "wobble": 0.08, "wobble_hz": 2.6,
		"squash": Vector2(1.12, 0.86), "k": 700.0, "damp": 24.0, "stretch": 0.1,
		"splash": 0.75, "ripple": 1.0, "rings": 2,
		"idle_style": "glint",
		"skip_fx": "fx_crystal_glints", "skip_n": 5, "skip_col": Color("#9ff0ff"), "sparkly": true,
		"perfect_fx": "fx_crystal_glints", "perfect_n": 8, "perfect_col": Color("#e0c8ff"),
		"air_fx": "fx_crystal_glints", "air_every": 0.22, "air_col": Color("#bff6ff"),
		"trail": Color("#a8f0ff"), "sink": "glow",
		"melody": [-5, -2, 0, 3, 5, 7], "chime": 2, "climb": 3,
	},
	"obj_golden_stone": {
		"pose": "coin", "fly_spin": 0.5, "perfect_pose": "glint",
		"arc": 1.0, "arc_pow": 2.15, "spin": 1.1, "wobble": 0.05,
		"squash": Vector2(1.28, 0.66), "k": 300.0, "damp": 14.0,
		"idle_style": "glint",
		"skip_fx": "fx_gold_glints", "skip_n": 3, "skip_col": Color("#ffd166"), "sparkly": true,
		"perfect_fx": "fx_gold_glints", "perfect_n": 7, "perfect_col": Color("#ffe9a3"),
		"air_fx": "fx_gold_glints", "air_every": 0.3, "air_col": Color("#ffe08a"),
		"trail": Color("#ffe08a"), "sink": "golden",
		"melody": [2, 5, 7, 10, 12, 14], "chime": 9, "climb": 4,
	},
	"obj_ninja_star": {
		# Spins flat and very fast like a thrown star, stays almost level, slices into the water
		"pose": "shuriken", "hop_pose": 0.5, "fly_spin": 1.6, "perfect_pose": "spin",
		"arc": 0.92, "arc_pow": 1.8, "spin": 2.2, "tilt": 0.3, "wobble": 0.0,
		"squash": Vector2(1.12, 0.86), "k": 650.0, "damp": 22.0, "stretch": 0.1,
		"splash": 0.6, "drops": 0.7, "ripple": 0.8, "rings": 2, "thin": true,
		"shake": 0.5, "launch": 1.4, "puff": 0.8, "idle_style": "spin", "idle_hz": 1.4,
		"skip_fx": "fx_ninja_slash", "skip_n": 2, "skip_col": Color("#e8f0ff"),
		"air_fx": "fx_ninja_slash", "air_every": 0.2, "air_col": Color("#e8f0ff"),
		"trail": Color("#c8d2e6"), "sink": "plip",
		"melody": [-5, 0, -2, 3, 0, 5, 3, 7], "chime": 2, "climb": 2,
	},
	"obj_shield": {
		# A round wooden shield thrown like a discus: heavy, flat, a slow wobble at the top; wood
		# floats, so it rocks on the surface before it goes under
		"pose": "discus", "hop_pose": 0.5, "fly_spin": 0.6, "perfect_pose": "lift",
		"arc": 0.86, "arc_pow": 1.9, "spin": 0.8, "tilt": 0.5, "wobble": 0.04, "wobble_hz": 1.4,
		"squash": Vector2(1.18, 0.82), "k": 420.0, "damp": 18.0, "stretch": 0.06,
		"splash": 1.3, "drops": 1.3, "ripple": 1.25, "rings": 3,
		"shake": 1.3, "launch": 0.8, "puff": 1.3, "idle_style": "bob", "idle": 0.7, "idle_hz": 0.8,
		"skip_fx": "fx_shield_splinters", "skip_n": 3, "skip_col": Color("#b9773c"),
		"trail": Color("#e6c89c"), "sink": "flutter", "sink_splash": 0.7,
		"melody": [2, 5, 7, 10, 12, 14], "chime": 9, "climb": 4,
	},
	"obj_seashell": {
		# Light and curved: lifts a little as it climbs, then rocks down like a falling leaf and
		# drifts to the bottom swaying
		"pose": "shell", "hop_pose": 0.5, "fly_spin": 0.7, "perfect_pose": "nod",
		"arc": 1.08, "arc_pow": 2.4, "spin": 0.9, "tilt": 0.6, "wobble": 0.1, "wobble_hz": 1.8,
		"squash": Vector2(1.2, 0.8), "k": 360.0, "damp": 13.0, "stretch": 0.08,
		"splash": 0.7, "drops": 0.7, "ripple": 1.0, "rings": 2, "thin": true,
		"shake": 0.5, "idle_style": "wobble",
		"skip_fx": "fx_shell_sand", "skip_n": 4, "skip_col": Color("#f2e2c4"),
		"trail": Color("#f6e6cc"), "sink": "heart", "sink_splash": 0.6,
		"melody": [0, 3, 5, 7, 10, 12], "chime": 7, "climb": 3,
	},
}


## The full feel of a throwable: the defaults with its own values on top.
static func feel(id: String) -> Dictionary:
	var f := DEFAULT_FEEL.duplicate()
	var own: Dictionary = FEEL.get(id, {})
	for k in own:
		f[k] = own[k]
	return f
