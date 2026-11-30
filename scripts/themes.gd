extends RefCounted
## Background themes. Purely cosmetic: every theme plays exactly the same and shares one best score.
## Art lives in art/backgrounds as bg_<id>_sky / _far / _mid / _liquid.png.
## Colors come from art/backgrounds/palettes.json.
##
## Liquid look:
##   wave       surface wave multiplier (visual only)
##   glow       liquid glow (lava, cosmic goo), 0 = none

static func all() -> Array:
	return [
		{
			"id": "lake_morning", "name": "Morning Lake",
			"liquid": Color("#62A6AE"), "splash": Color("#88C9CF"), "splash_dark": Color("#4C92A0"), "foam": Color("#F2EDCA"),
			"glow_color": Color("#000000"),
			"wave": 1.0, "glow": 0.0,
		},
		{
			"id": "tropical_beach", "name": "Tropical Beach",
			"liquid": Color("#419B91"), "splash": Color("#8DD8C1"), "splash_dark": Color("#4EA79F"), "foam": Color("#FFE4B1"),
			"glow_color": Color("#000000"),
			"wave": 1.5, "glow": 0.0,
		},
		{
			"id": "swamp", "name": "Swamp",
			"liquid": Color("#738D74"), "splash": Color("#9DBA89"), "splash_dark": Color("#618A74"), "foam": Color("#EBDE9F"),
			"glow_color": Color("#000000"),
			"wave": 0.5, "glow": 0.0,
		},
		{
			"id": "frozen_lake", "name": "Frozen Lake",
			"liquid": Color("#576E8C"), "splash": Color("#B7D7D7"), "splash_dark": Color("#86AEBD"), "foam": Color("#F5EBD2"),
			"glow_color": Color("#000000"),
			"wave": 0.4, "glow": 0.0,
		},
		{
			"id": "lava_volcano", "name": "Lava Volcano",
			"liquid": Color("#D46B4C"), "splash": Color("#F99D53"), "splash_dark": Color("#D9774F"), "foam": Color("#FFDA8B"),
			"glow_color": Color("#ff5400"),
			"wave": 0.7, "glow": 0.8,
		},
		{
			"id": "candy_land", "name": "Candy Land",
			"liquid": Color("#EFA6B9"), "splash": Color("#EFB1C4"), "splash_dark": Color("#C97F9A"), "foam": Color("#FFE4BB"),
			"glow_color": Color("#000000"),
			"wave": 0.6, "glow": 0.0,
		},
		{
			"id": "space", "name": "Space",
			"liquid": Color("#513E61"), "splash": Color("#A58BBD"), "splash_dark": Color("#74598B"), "foam": Color("#F2D5AD"),
			"glow_color": Color("#c77dff"),
			"wave": 1.2, "glow": 0.4,
		},
		{
			"id": "chocolate_factory", "name": "Chocolate Factory",
			"liquid": Color("#8E594E"), "splash": Color("#AC7860"), "splash_dark": Color("#76534E"), "foam": Color("#F0C69B"),
			"glow_color": Color("#000000"),
			"wave": 0.45, "glow": 0.0,
		},
	]
