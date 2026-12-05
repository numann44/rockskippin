extends RefCounted
## Obstacles that show WHY a rhythm break happens. Purely presentational: the hop times are decided
## by main.gd, an obstacle only makes the coming LONG or QUICK skip readable one skip ahead.
##
## - LONG: something sits ON the water and the stone clears it with a high arc.
## - QUICK: something hangs or hovers LOW over the water and the stone zips UNDER it with a flat hop.
##
## Art (art packs 9 and 13, art/obstacles): <id>.png idle and <id>_react.png reaction (same canvas).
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
## scale: QUICK only, draw size by what the creature is (it grows or shrinks upward, the gap under it stays)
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
	"obs_dragonflies": {"kind": "quick", "scale": 1.2, "hang": false},
	"obs_snow_sprites": {"kind": "quick", "hang": false},
	"obs_cinder_moths": {"kind": "quick", "hang": false},
	"obs_candy_bees": {"kind": "quick", "hang": false},
	"obs_mini_ufo": {"kind": "quick", "hang": false},
	"obs_space_jelly": {"kind": "quick", "hang": false},
	"obs_sprinkle_birds": {"kind": "quick", "hang": false},
	# Art pack 13: single flying characters (nothing hangs on a rope any more). Their art fills the
	# canvas, so "scale" sizes each one by what it is: small critters (bee, firefly, kingfisher) well
	# under 1, big ones (heron, UFO-sized things) near or above 1. Presentation only: the lowest point
	# always sits QUICK_GAP above the water, so hops and timing do not change.
	"obs_kingfisher": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_dandelion_ride": {"kind": "quick", "scale": 0.75, "hang": false},
	"obs_bumblebee": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_firefly": {"kind": "quick", "scale": 0.65, "hang": false},
	"obs_heron": {"kind": "quick", "scale": 1.2, "hang": false},
	"obs_seagull": {"kind": "quick", "scale": 0.85, "hang": false},
	"obs_parrot_flight": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_flying_fish": {"kind": "quick", "scale": 0.75, "hang": false},
	"obs_owl_flight": {"kind": "quick", "scale": 0.85, "hang": false},
	"obs_puffin": {"kind": "quick", "scale": 0.75, "hang": false},
	"obs_ember_bat_flight": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_phoenix_chick": {"kind": "quick", "scale": 0.85, "hang": false},
	"obs_gummy_balloons": {"kind": "quick", "scale": 0.9, "hang": false},
	"obs_bonbon_butterfly": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_astro_cat": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_cream_cloud": {"kind": "quick", "scale": 0.85, "hang": false},
	"obs_wrapper_plane": {"kind": "quick", "scale": 0.8, "hang": false},
	# Art packs 15-22: creatures native to each map, with a second idle frame (<id>_idle2)
	# Lava Volcano (pack 15)
	"obs_magma_blob": {"kind": "long", "fallback": "obstacle_lava_rock"},
	"obs_basalt_trio": {"kind": "long", "fallback": "obstacle_lava_rock"},
	"obs_lava_serpent": {"kind": "long", "fallback": "obstacle_lava_rock"},
	"obs_pumice_toad": {"kind": "long", "fallback": "obstacle_lava_rock"},
	"obs_flame_wisp": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_ember_dragonling": {"kind": "quick", "scale": 0.85, "hang": false},
	"obs_smoke_puffling": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_cinder_hummingbird": {"kind": "quick", "scale": 0.7, "hang": false},
	# Frozen Lake (pack 16)
	"obs_narwhal": {"kind": "long", "fallback": "obstacle_iceberg"},
	"obs_penguin_floe": {"kind": "long", "fallback": "obstacle_iceberg"},
	"obs_walrus_nap": {"kind": "long", "fallback": "obstacle_iceberg"},
	"obs_igloo_floe": {"kind": "long", "fallback": "obstacle_iceberg"},
	"obs_arctic_tern": {"kind": "quick", "scale": 0.75, "hang": false},
	"obs_aurora_ray": {"kind": "quick", "scale": 0.9, "hang": false},
	"obs_frost_fairy": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_snow_cloudlet": {"kind": "quick", "scale": 0.7, "hang": false},
	# Candy Land (pack 17)
	"obs_jelly_whale": {"kind": "long", "fallback": "obstacle_gummy_bear"},
	"obs_marshmallow_hippo": {"kind": "long", "fallback": "obstacle_gummy_bear"},
	"obs_licorice_serpent": {"kind": "long", "fallback": "obstacle_gummy_bear"},
	"obs_ice_cream_iceberg": {"kind": "long", "fallback": "obstacle_gummy_bear"},
	"obs_caramel_balloon": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_cotton_candy_cloud": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_macaron_moth": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_peppermint_bird": {"kind": "quick", "scale": 0.75, "hang": false},
	# Chocolate Factory (pack 18)
	"obs_bonbon_sub": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_praline_hippo": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_toffee_snail": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_whisk_robot": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_foil_bird": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_cream_puff_ghost": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_steam_puff_chef": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_sugar_drone": {"kind": "quick", "scale": 0.75, "hang": false},
	# Space (pack 19)
	"obs_moon_whale": {"kind": "long", "fallback": "obstacle_asteroid"},
	"obs_planetling": {"kind": "long", "fallback": "obstacle_asteroid"},
	"obs_satellite_bot": {"kind": "long", "fallback": "obstacle_asteroid"},
	"obs_star_slug": {"kind": "long", "fallback": "obstacle_asteroid"},
	"obs_comet_sprite": {"kind": "quick", "scale": 0.75, "hang": false},
	"obs_rocket_pup": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_space_manta": {"kind": "quick", "scale": 0.85, "hang": false},
	"obs_jetpack_snail": {"kind": "quick", "scale": 0.75, "hang": false},
	# Swamp (pack 20)
	"obs_mossy_gator": {"kind": "long", "fallback": "obstacle_croc"},
	"obs_frog_choir": {"kind": "long", "fallback": "obstacle_croc"},
	"obs_bog_peeker": {"kind": "long", "fallback": "obstacle_croc"},
	"obs_toadstool_raft": {"kind": "long", "fallback": "obstacle_croc"},
	"obs_will_o_wisp": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_luna_moth": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_spore_puff": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_gliding_frog": {"kind": "quick", "scale": 0.75, "hang": false},
	# Tropical Beach (pack 21)
	"obs_dolphin_arc": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_pufferfish": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_manatee_nap": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_flamingo_wade": {"kind": "long", "fallback": "obstacle_rock"},
	"obs_pelican": {"kind": "quick", "scale": 0.85, "hang": false},
	"obs_toucan": {"kind": "quick", "scale": 0.8, "hang": false},
	"obs_hibiscus_butterfly": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_flying_squid": {"kind": "quick", "scale": 0.75, "hang": false},
	# Morning Lake (pack 22)
	"obs_swan_pair": {"kind": "long", "fallback": "obstacle_log"},
	"obs_beaver_float": {"kind": "long", "fallback": "obstacle_log"},
	"obs_swallow": {"kind": "quick", "scale": 0.7, "hang": false},
	"obs_butterfly_pair": {"kind": "quick", "scale": 0.75, "hang": false},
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
	# Pack 22: the swans and the beaver join the lake's own animals
	"lake_morning": [["obs_swan_pair", "obs_beaver_float", "obs_log", "obs_lilypads", "obs_turtle", "obs_rowboat", "obs_ducks"],
		["obs_swallow", "obs_butterfly_pair", "obs_dragonflies", "obs_kingfisher", "obs_dandelion_ride", "obs_bumblebee"]],
	# Pack 21: sea creatures; the lake log, rowboat and dragonflies are gone
	"tropical_beach": [["obs_dolphin_arc", "obs_pufferfish", "obs_manatee_nap", "obs_flamingo_wade", "obs_turtle", "obs_crab_ring"],
		["obs_pelican", "obs_toucan", "obs_hibiscus_butterfly", "obs_flying_squid", "obs_seagull", "obs_parrot_flight",
		"obs_flying_fish"]],
	# Pack 20: bog creatures; the lake log, lilypads and ducks are gone
	"swamp": [["obs_mossy_gator", "obs_frog_choir", "obs_bog_peeker", "obs_toadstool_raft", "obs_turtle"],
		["obs_will_o_wisp", "obs_luna_moth", "obs_spore_puff", "obs_gliding_frog", "obs_firefly", "obs_heron",
		"obs_dragonflies"]],
	# Pack 16: the rowboat was a lake boat; the seal, sprites, owl and puffin are native here
	"frozen_lake": [["obs_narwhal", "obs_penguin_floe", "obs_walrus_nap", "obs_igloo_floe", "obs_seal_floe"],
		["obs_arctic_tern", "obs_aurora_ray", "obs_frost_fairy", "obs_snow_cloudlet", "obs_snow_sprites",
		"obs_owl_flight", "obs_puffin"]],
	# Pack 15: only creatures native to the volcano (the tortoise and the bat were lake animals in costume)
	"lava_volcano": [["obs_magma_blob", "obs_basalt_trio", "obs_lava_serpent", "obs_pumice_toad", "obs_salamander_rock"],
		["obs_flame_wisp", "obs_ember_dragonling", "obs_smoke_puffling", "obs_cinder_hummingbird",
		"obs_cinder_moths", "obs_phoenix_chick"]],
	"candy_land": [["obs_jelly_whale", "obs_marshmallow_hippo", "obs_licorice_serpent", "obs_ice_cream_iceberg",
		"obs_gummy_donut", "obs_cupcake_boat"],
		["obs_caramel_balloon", "obs_cotton_candy_cloud", "obs_macaron_moth", "obs_peppermint_bird",
		"obs_candy_bees", "obs_gummy_balloons", "obs_bonbon_butterfly"]],
	# Pack 19: space creatures join the asteroid buddy, astro duck, UFO, jelly and cat
	"space": [["obs_moon_whale", "obs_planetling", "obs_satellite_bot", "obs_star_slug", "obs_asteroid_buddy",
		"obs_astro_duck"],
		["obs_comet_sprite", "obs_rocket_pup", "obs_space_manta", "obs_jetpack_snail", "obs_mini_ufo", "obs_space_jelly",
		"obs_astro_cat"]],
	# Pack 18: the wafer raft and marshmallow ducks were the lake's rowboat and ducks in costume
	"chocolate_factory": [["obs_bonbon_sub", "obs_praline_hippo", "obs_toffee_snail", "obs_whisk_robot"],
		["obs_foil_bird", "obs_cream_puff_ghost", "obs_steam_puff_chef", "obs_sugar_drone",
		"obs_sprinkle_birds", "obs_cream_cloud", "obs_wrapper_plane"]],
}


## The obstacle ids a map uses for a break kind ("long" / "quick")
static func for_theme(theme_id: String, kind: String) -> Array:
	var lists: Array = BY_THEME.get(theme_id, BY_THEME["lake_morning"])
	return lists[0] if kind == "long" else lists[1]
