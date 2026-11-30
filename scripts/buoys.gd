extends Node2D
## Floating distance buoys every 25 m, bobbing on the liquid.

var tex: Texture2D
var start_x := 0.0
var px_per_meter := 50.0
var every_m := 25
var view_center_x := 0.0
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var spacing := every_m * px_per_meter
	var first := maxi(1, int(floor((view_center_x - 700.0 - start_x) / spacing)))
	for i in range(first, first + 3):
		var x := start_x + i * spacing
		var bob := sin(_time * 2.0 + i) * 4.0
		if tex:
			var s := 74.0
			draw_texture_rect(tex, Rect2(x - s / 2.0, -s * 0.78 + bob, s, s), false)
		else:
			draw_circle(Vector2(x, bob - 12.0), 16.0, Color("#ff6b6b"))
		draw_string(font, Vector2(x - 40, -70 + bob), "%d m" % (i * every_m), HORIZONTAL_ALIGNMENT_CENTER, 80, 22, Color(1, 1, 1, 0.95))
