extends RefCounted
## Things the player can throw. Art: art/throwables/<id>.png (side view) and
## <id>_spin.png (8-frame spin strip). If art is missing a placeholder is drawn in code.
## Purely cosmetic: every throwable flies exactly the same.

static func all() -> Array:
	return [
		{"id": "stone_classic", "name": "Classic Stone", "rx": 22.0, "ry": 9.5, "color": Color("#8d929c"), "detail": Color("#c4c8cf"), "wobble": 0.10},
		{"id": "stone_pebble_small", "name": "Tiny Pebble", "rx": 14.0, "ry": 8.0, "color": Color("#b0a493"), "detail": Color("#e3d8c6"), "wobble": 0.06},
		{"id": "stone_heavy", "name": "Grumpy Rock", "rx": 30.0, "ry": 13.0, "color": Color("#6d6a75"), "detail": Color("#9a97a3"), "wobble": 0.18},
		{"id": "stone_heart", "name": "Heart Stone", "rx": 21.0, "ry": 10.0, "color": Color("#f28fb0"), "detail": Color("#ffd1e0"), "wobble": 0.14},
		{"id": "obj_pancake", "name": "Pancake", "rx": 26.0, "ry": 8.0, "color": Color("#e8b064"), "detail": Color("#fff1a8"), "wobble": 0.04},
		{"id": "obj_vinyl", "name": "Vinyl Record", "rx": 28.0, "ry": 4.5, "color": Color("#23232b"), "detail": Color("#e63946"), "wobble": 0.0},
		{"id": "obj_pizza_slice", "name": "Pizza Slice", "rx": 25.0, "ry": 7.0, "color": Color("#f4a259"), "detail": Color("#d62828"), "wobble": 0.12},
		{"id": "obj_frisbee", "name": "Frisbee", "rx": 27.0, "ry": 6.0, "color": Color("#4cc9f0"), "detail": Color("#ffffff"), "wobble": 0.0},
		{"id": "obj_cookie", "name": "Cookie", "rx": 20.0, "ry": 7.5, "color": Color("#c98a4b"), "detail": Color("#4a2c17"), "wobble": 0.08},
		{"id": "obj_rubber_duck_flat", "name": "Squashed Duck", "rx": 24.0, "ry": 11.0, "color": Color("#ffd60a"), "detail": Color("#ff8c00"), "wobble": 0.15},
		{"id": "obj_crystal_shard", "name": "Crystal Shard", "rx": 22.0, "ry": 8.0, "color": Color("#7ae7ff"), "detail": Color("#ffffff"), "wobble": 0.2},
		{"id": "obj_golden_stone", "name": "Golden Stone", "rx": 22.0, "ry": 9.5, "color": Color("#ffc94a"), "detail": Color("#fff3c4"), "wobble": 0.10},
	]
