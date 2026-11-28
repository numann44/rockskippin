extends Control
## Result screen stars that pop in one by one.

var count := 0
var _t := 0.0
const DELAY := 0.28

func show_stars(n: int) -> void:
	count = n
	_t = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if _t < 2.0:
		_t += delta
		queue_redraw()

func _star(center: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * i / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	return pts

func _draw() -> void:
	var unit := size.y
	var spacing := unit * 0.85
	var mid := size / 2.0
	for i in 3:
		var c := mid + Vector2((i - 1) * spacing, 0.0)
		var r := unit * (0.34 if i != 1 else 0.42)
		draw_colored_polygon(_star(c, r * 1.1), Color(0, 0, 0, 0.35))
		draw_colored_polygon(_star(c, r), Color(1, 1, 1, 0.15))
		if i < count:
			var k := clampf((_t - DELAY * (i + 1)) / 0.22, 0.0, 1.0)
			if k > 0.0:
				var pop := 1.0 + sin(k * PI) * 0.35
				draw_colored_polygon(_star(c, r * k * pop), Color("#ffd166"))
				draw_colored_polygon(_star(c + Vector2(-r * 0.12, -r * 0.12), r * 0.45 * k), Color("#fff1c1"))
