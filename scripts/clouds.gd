extends Node2D
## Yumuşak, sade bulutlar.

var color := Color.WHITE
var width := 3000.0

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var count := 7
	for i in count:
		var cx := (float(i) + rng.randf_range(0.0, 0.6)) * width / count
		var cy := rng.randf_range(-400.0, -270.0)
		var s := rng.randf_range(0.7, 1.3)
		var shade := Color(color.darkened(0.08), 0.75)
		var body := Color(color, 0.85)
		var puffs := [Vector2(-50, 6), Vector2(-15, -12), Vector2(25, -6), Vector2(55, 8), Vector2(0, 10)]
		var radii := [26.0, 34.0, 30.0, 22.0, 28.0]
		for j in puffs.size():
			draw_circle(Vector2(cx, cy) + (puffs[j] as Vector2) * s + Vector2(0, 5), float(radii[j]) * s, shade)
		for j in puffs.size():
			draw_circle(Vector2(cx, cy) + (puffs[j] as Vector2) * s, float(radii[j]) * s, body)
