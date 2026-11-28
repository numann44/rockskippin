extends Node2D
## Rings spreading on the liquid surface.

const LIFE := 1.2
var rings: Array = []
var color := Color.WHITE

func add(pos: Vector2, max_r: float) -> void:
	rings.append({"p": pos, "t": 0.0, "r": max_r})
	rings.append({"p": pos, "t": -0.14, "r": max_r * 0.65})

func _process(delta: float) -> void:
	if rings.is_empty():
		return
	for r in rings:
		r["t"] += delta
	rings = rings.filter(func(r): return r["t"] < LIFE)
	queue_redraw()

func _draw() -> void:
	for r in rings:
		var t: float = r["t"]
		if t < 0.0:
			continue
		var k := t / LIFE
		var rad := lerpf(6.0, r["r"], 1.0 - pow(1.0 - k, 3.0))
		var a := (1.0 - k) * 0.85
		draw_set_transform(r["p"], 0.0, Vector2(1.0, 0.2))
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 48, Color(color, a), 5.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
