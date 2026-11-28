extends Node2D
## Seamlessly tiling hill silhouette, optionally with pine trees on top.

var color := Color.DIM_GRAY
var tree_color := Color.DARK_GREEN
var width := 2400.0
var base_height := 120.0
var amp := 50.0
var seed_val := 0.0
var trees := false
var tree_scale := 1.0

func height_at(x: float) -> float:
	var t := x / width * TAU
	return base_height + amp * (0.6 * sin(t * 2.0 + seed_val) + 0.3 * sin(t * 5.0 + seed_val * 2.3) + 0.1 * sin(t * 11.0 + seed_val * 0.7))

func _draw() -> void:
	var pts := PackedVector2Array()
	var steps := 96
	for i in steps + 1:
		var x := width * float(i) / steps
		pts.append(Vector2(x, -height_at(x)))
	pts.append(Vector2(width, 40.0))
	pts.append(Vector2(0.0, 40.0))
	draw_colored_polygon(pts, color)

	if trees:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(seed_val * 1000.0) + 3
		var count := 46
		for i in count:
			var x := (float(i) + rng.randf_range(0.1, 0.9)) * width / count
			var h := rng.randf_range(38.0, 70.0) * tree_scale
			var w := h * 0.42
			var base_y := -height_at(x) + 6.0
			var c := tree_color.darkened(rng.randf_range(0.0, 0.18))
			for tier in 3:
				var ty := base_y - h * tier * 0.28
				var tw := w * (1.0 - tier * 0.22)
				draw_colored_polygon(PackedVector2Array([
					Vector2(x - tw, ty),
					Vector2(x + tw, ty),
					Vector2(x, ty - h * 0.5),
				]), c)
