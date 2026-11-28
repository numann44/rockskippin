extends Node2D
## Her 10 metrede bir mesafe direği.

var start_x := 30.0
var px_per_meter := 50.0
var count := 60

func _draw() -> void:
	var font := ThemeDB.fallback_font
	for i in range(1, count + 1):
		var m := i * 10
		var x := start_x + m * px_per_meter
		var wood := Color("#7a5236")
		draw_rect(Rect2(x - 4, -78, 8, 110), wood)
		draw_rect(Rect2(x - 4, -78, 3, 110), wood.lightened(0.15))
		var flag := Color("#ff6b6b") if i % 5 != 0 else Color("#ffd166")
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + 4, -78), Vector2(x + 34, -68), Vector2(x + 4, -58),
		]), flag)
		draw_string(font, Vector2(x - 20, -86), "%d m" % m, HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Color(1, 1, 1, 0.9))
