extends RefCounted
## Level themes. Each level uses one theme.
## Art: drop PNGs named bg_<id>_sky / _far / _mid / _liquid into art/ and they are
## used automatically; otherwise placeholder art is drawn in code from these colors.
##
## Liquid behaviour:
##   wave      wave height multiplier
##   keep      horizontal speed kept on each skip (1.0 normal, >1 slippery, <1 sticky)
##   bounce    skip height multiplier
##   gravity   gravity multiplier
##   glow      liquid glow (like lava), 0 = none
##   stars     star density in the sky, 0 = none

static func all() -> Array:
	return [
		{
			"id": "lake_morning", "name": "Morning Lake",
			"sky_top": Color("#7ec8e3"), "sky_horizon": Color("#ffe3b3"), "sun": Color("#fff4d6"),
			"clouds": Color("#ffffff"), "far": Color("#a7bccb"), "mid": Color("#6f9a83"), "trees": Color("#41705d"),
			"liquid_shallow": Color("#5cc2d1"), "liquid_deep": Color("#1d4e6e"), "foam": Color("#ffffff"),
			"splash": Color("#e8fbff"), "glow_color": Color("#000000"),
			"shore": Color("#5b5560"), "shore_top": Color("#86a35e"),
			"wave": 1.0, "keep": 1.0, "bounce": 1.0, "gravity": 1.0, "glow": 0.0, "stars": 0.0,
			"goals": [5, 10, 15],
		},
		{
			"id": "tropical_beach", "name": "Tropical Beach",
			"sky_top": Color("#ff9a8b"), "sky_horizon": Color("#ffd29d"), "sun": Color("#fff0c2"),
			"clouds": Color("#ffe1d6"), "far": Color("#e3a48f"), "mid": Color("#f2d49b"), "trees": Color("#2f8f6b"),
			"liquid_shallow": Color("#3fe0d0"), "liquid_deep": Color("#0e6f8a"), "foam": Color("#ffffff"),
			"splash": Color("#e6fffb"), "glow_color": Color("#000000"),
			"shore": Color("#e8c98f"), "shore_top": Color("#f6e2b3"),
			"wave": 1.5, "keep": 1.0, "bounce": 1.05, "gravity": 1.0, "glow": 0.0, "stars": 0.0,
			"goals": [6, 11, 16],
		},
		{
			"id": "swamp", "name": "Swamp",
			"sky_top": Color("#3f5a4c"), "sky_horizon": Color("#a7b77a"), "sun": Color("#e9f0b5"),
			"clouds": Color("#c9d3a8"), "far": Color("#55705a"), "mid": Color("#3d5a43"), "trees": Color("#29402f"),
			"liquid_shallow": Color("#6b8f3c"), "liquid_deep": Color("#22361c"), "foam": Color("#d6e59a"),
			"splash": Color("#c9e27f"), "glow_color": Color("#000000"),
			"shore": Color("#4a3f35"), "shore_top": Color("#6e8a3a"),
			"wave": 0.5, "keep": 0.95, "bounce": 0.9, "gravity": 1.0, "glow": 0.0, "stars": 0.15,
			"goals": [4, 8, 12],
		},
		{
			"id": "frozen_lake", "name": "Frozen Lake",
			"sky_top": Color("#1b2a4a"), "sky_horizon": Color("#7fd6c2"), "sun": Color("#e8fff9"),
			"clouds": Color("#c5e9f0"), "far": Color("#dfefff"), "mid": Color("#9fc3d9"), "trees": Color("#5a7f99"),
			"liquid_shallow": Color("#bfeaf5"), "liquid_deep": Color("#3c7ea6"), "foam": Color("#ffffff"),
			"splash": Color("#ffffff"), "glow_color": Color("#000000"),
			"shore": Color("#8aa0b3"), "shore_top": Color("#ffffff"),
			"wave": 0.4, "keep": 1.05, "bounce": 0.85, "gravity": 1.0, "glow": 0.0, "stars": 0.6,
			"goals": [6, 12, 18],
		},
		{
			"id": "lava_volcano", "name": "Lava Volcano",
			"sky_top": Color("#2a1020"), "sky_horizon": Color("#ff6b35"), "sun": Color("#ffd166"),
			"clouds": Color("#5a3040"), "far": Color("#3a2230"), "mid": Color("#24151d"), "trees": Color("#1a0f15"),
			"liquid_shallow": Color("#ff9f1c"), "liquid_deep": Color("#8c1c13"), "foam": Color("#fff3b0"),
			"splash": Color("#ffd166"), "glow_color": Color("#ff5400"),
			"shore": Color("#2d2327"), "shore_top": Color("#4a3a40"),
			"wave": 0.7, "keep": 0.96, "bounce": 1.12, "gravity": 1.0, "glow": 1.0, "stars": 0.0,
			"goals": [5, 10, 14],
		},
		{
			"id": "candy_land", "name": "Candy Land",
			"sky_top": Color("#ffc6e6"), "sky_horizon": Color("#fff1c9"), "sun": Color("#ffffff"),
			"clouds": Color("#ffffff"), "far": Color("#f7a8d8"), "mid": Color("#b8e986"), "trees": Color("#ff6fb5"),
			"liquid_shallow": Color("#ffb3d1"), "liquid_deep": Color("#d9548f"), "foam": Color("#fff5fa"),
			"splash": Color("#fff0f7"), "glow_color": Color("#000000"),
			"shore": Color("#c98bdb"), "shore_top": Color("#fff5fa"),
			"wave": 0.6, "keep": 0.92, "bounce": 1.08, "gravity": 1.0, "glow": 0.0, "stars": 0.0,
			"goals": [4, 9, 13],
		},
		{
			"id": "space", "name": "Space",
			"sky_top": Color("#0b0623"), "sky_horizon": Color("#3a1d6e"), "sun": Color("#b7a6ff"),
			"clouds": Color("#5b3c9e"), "far": Color("#2a1a55"), "mid": Color("#1c1140"), "trees": Color("#6a4cc2"),
			"liquid_shallow": Color("#9b5de5"), "liquid_deep": Color("#2b0f54"), "foam": Color("#e0c3fc"),
			"splash": Color("#f1e3ff"), "glow_color": Color("#c77dff"),
			"shore": Color("#3b2d5c"), "shore_top": Color("#8f7bd6"),
			"wave": 1.2, "keep": 1.0, "bounce": 1.0, "gravity": 0.6, "glow": 0.4, "stars": 1.0,
			"goals": [7, 13, 20],
		},
		{
			"id": "chocolate_factory", "name": "Chocolate Factory",
			"sky_top": Color("#6b4226"), "sky_horizon": Color("#e6b17e"), "sun": Color("#ffe8c2"),
			"clouds": Color("#c98f5f"), "far": Color("#8a5a3b"), "mid": Color("#5c3a24"), "trees": Color("#b0b7bf"),
			"liquid_shallow": Color("#8b5a2b"), "liquid_deep": Color("#3b2314"), "foam": Color("#d9a874"),
			"splash": Color("#a8703f"), "glow_color": Color("#000000"),
			"shore": Color("#4b3b33"), "shore_top": Color("#c7a17a"),
			"wave": 0.45, "keep": 0.9, "bounce": 0.95, "gravity": 1.0, "glow": 0.0, "stars": 0.0,
			"goals": [4, 8, 12],
		},
	]
