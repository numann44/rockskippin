extends RefCounted
## Seviye verileri. Yeni seviye eklemek için listeye yeni bir sözlük eklemek yeterli.

static func all() -> Array:
	return [
		{
			"name": "Sabah Gölü",
			"sky_top": Color("#7ec8e3"),
			"sky_horizon": Color("#ffe3b3"),
			"sun": Color("#fff4d6"),
			"clouds": Color("#ffffff"),
			"hills_far": Color("#a7bccb"),
			"hills_near": Color("#6f9a83"),
			"trees": Color("#41705d"),
			"water_shallow": Color("#5cc2d1"),
			"water_deep": Color("#1d4e6e"),
			"shore": Color("#5b5560"),
			"shore_top": Color("#86a35e"),
			"stone": {"rx": 22.0, "ry": 9.5, "color": Color("#8d929c"), "wobble": 0.10},
			"stars": [5, 10, 15],
		},
	]
