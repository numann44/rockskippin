extends RefCounted
## Obstacles that show WHY a rhythm break happens. Purely presentational: the hop times are decided
## by main.gd, an obstacle only makes the coming LONG or QUICK skip readable one skip ahead.
##
## - LONG: something sits ON the water and the stone clears it with a high arc.
## - QUICK: something hangs or hovers LOW over the water and the stone zips UNDER it with a flat hop.
##
## Art (art pack 9, art/obstacles): <id>.png idle and <id>_react.png reaction (same canvas).
##   LONG  640x480, waterline at y = 400 (nothing drawn below it).
##   QUICK 640x720, bottom edge = water, the bottom 220 px empty; hanging ones add <id>_rope.png
##   (640x256, tiles vertically) which is repeated up to the top of the screen.
## Until the art arrives LONG obstacles use the older obstacle art (FALLBACK) and QUICK ones a plain
## code-drawn placeholder.

## Canvas layout of the pack 9 art (pixels)
const LONG_CANVAS := Vector2(640, 480)
const LONG_WATERLINE := 400.0
## Highest point the art may reach (y from the top); the arc is raised to clear it
const LONG_TOP := 110.0
const QUICK_CANVAS := Vector2(640, 720)
## Lowest point the art may reach (y from the top); the stone's flat hop stays under it
const QUICK_BOTTOM := 480.0
const ROPE_SIZE := Vector2(640, 256)
## World size: canvas pixels to world units
const LONG_SCALE := 0.42
const QUICK_SCALE := 0.55
## QUICK art is lifted so its lowest point sits this high above the water (world units)
const QUICK_GAP := 92.0

## kind: "long" or "quick"; hang: true when it hangs from a rope/branch (QUICK only);
## scale: QUICK only, draws a small critter bigger (it grows upward, the gap under it stays)
const ALL := {
	"obs_log": {"kind": "long", "fallback": "obstacle_log"},
	"obs_lilypads": {"kind": "long", "fallback": "obstacle_croc"},
	"obs_turtle": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_rowboat": {"kind": "long", "fallback": "obstacle_log"},
	"obs_ducks": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_crab_ring": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_seal_floe": {"kind": "long", "fallback": "obstacle_iceberg"},
	"obs_magma_tortoise": {"kind": "long", "fallback": "obstacle_lava_rock"},
	"obs_salamander_rock": {"kind": "long", "fallback": "obstacle_lava_rock"},
	"obs_gummy_donut": {"kind": "long", "fallback": "obstacle_gummy_bear"},
	"obs_cupcake_boat": {"kind": "long", "fallback": "obstacle_gummy_bear"},
	"obs_asteroid_buddy": {"kind": "long", "fallback": "obstacle_asteroid"},
	"obs_astro_duck": {"kind": "long", "fallback": "obstacle_asteroid"},
	"obs_wafer_raft": {"kind": "long", "fallback": "obstacle_log"},
	"obs_marshmallow_ducks": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_willow": {"kind": "quick", "hang": true},
	"obs_spider": {"kind": "quick", "scale": 1.3, "hang": true},
	"obs_dragonflies": {"kind": "quick", "scale": 1.2, "hang": false},
	"obs_birdfeeder": {"kind": "quick", "hang": true},
	"obs_monkey": {"kind": "quick", "hang": true},
	"obs_parrot_swing": {"kind": "quick", "hang": true},
	"obs_icicle_owl": {"kind": "quick", "hang": true},
	"obs_snow_sprites": {"kind": "quick", "hang": false},
	"obs_ember_bat": {"kind": "quick", "hang": true},
	"obs_cinder_moths": {"kind": "quick", "hang": false},
	"obs_gummy_worm": {"kind": "quick", "scale": 1.25, "hang": true},
	"obs_candy_bees": {"kind": "quick", "hang": false},
	"obs_mini_ufo": {"kind": "quick", "hang": false},
	"obs_space_jelly": {"kind": "quick", "hang": false},
	"obs_marshmallow_hook": {"kind": "quick", "scale": 1.25, "hang": true},
	"obs_sprinkle_birds": {"kind": "quick", "hang": false},
}

## Alpha bounding box of the older obstacle art (512x512): left, top, right, bottom
const FALLBACK_BOX := {
	"obstacle_log": [33, 116, 479, 395],
	"obstacle_croc": [33, 191, 479, 320],
	"obstacle_iceberg": [33, 77, 479, 434],
	"obstacle_lava_rock": [33, 77, 479, 434],
	"obstacle_gummy_bear": [93, 33, 418, 479],
	"obstacle_asteroid": [33, 63, 479, 448],
	"obstacle_rock": [33, 128, 479, 384],
}

## Which obstacles each map uses: [LONG ids, QUICK ids]
const BY_THEME := {
	"lake_morning": [["obs_log", "obs_lilypads", "obs_turtle", "obs_rowboat", "obs_ducks"],
		["obs_willow", "obs_spider", "obs_dragonflies", "obs_birdfeeder"]],
	"tropical_beach": [["obs_log", "obs_turtle", "obs_rowboat", "obs_crab_ring"],
		["obs_dragonflies", "obs_monkey", "obs_parrot_swing"]],
	"swamp": [["obs_log", "obs_lilypads", "obs_turtle", "obs_ducks"],
		["obs_willow", "obs_spider", "obs_dragonflies"]],
	"frozen_lake": [["obs_seal_floe", "obs_rowboat"],
		["obs_icicle_owl", "obs_snow_sprites", "obs_birdfeeder"]],
	"lava_volcano": [["obs_magma_tortoise", "obs_salamander_rock"],
		["obs_ember_bat", "obs_cinder_moths"]],
	"candy_land": [["obs_gummy_donut", "obs_cupcake_boat"],
		["obs_gummy_worm", "obs_candy_bees"]],
	"space": [["obs_asteroid_buddy", "obs_astro_duck"],
		["obs_mini_ufo", "obs_space_jelly"]],
	"chocolate_factory": [["obs_wafer_raft", "obs_marshmallow_ducks"],
		["obs_marshmallow_hook", "obs_sprinkle_birds"]],
}


## The obstacle ids a map uses for a break kind ("long" / "quick")
static func for_theme(theme_id: String, kind: String) -> Array:
	var lists: Array = BY_THEME.get(theme_id, BY_THEME["lake_morning"])
	return lists[0] if kind == "long" else lists[1]
