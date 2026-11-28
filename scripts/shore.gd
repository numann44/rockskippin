extends Node2D
## Rocky shore the stone is thrown from, with swaying reeds.

var rock_color := Color("#5b5560")
var grass_color := Color("#86a35e")
var _time := 0.0

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	var top := PackedVector2Array([
		Vector2(-1400, -96), Vector2(-900, -104), Vector2(-500, -100), Vector2(-200, -108),
		Vector2(-60, -110), Vector2(20, -106), Vector2(52, -98), Vector2(70, -78),
		Vector2(82, -44), Vector2(92, -8), Vector2(98, 20),
	])
	var body := top.duplicate()
	body.append(Vector2(98, 400))
	body.append(Vector2(-1400, 400))
	draw_colored_polygon(body, rock_color)

	# Light and shadow layers on the rock
	var light := PackedVector2Array([
		Vector2(-1400, -96), Vector2(-900, -104), Vector2(-500, -100), Vector2(-200, -108),
		Vector2(-60, -110), Vector2(20, -106), Vector2(52, -98), Vector2(40, -80),
		Vector2(-200, -84), Vector2(-1400, -78),
	])
	draw_colored_polygon(light, rock_color.lightened(0.12))
	draw_colored_polygon(PackedVector2Array([
		Vector2(70, -78), Vector2(82, -44), Vector2(92, -8), Vector2(98, 20), Vector2(60, 20), Vector2(50, -30),
	]), rock_color.darkened(0.2))

	# Grass strip
	var grass := PackedVector2Array(top.slice(0, 7))
	draw_polyline(grass, grass_color, 8.0, true)

	# Boulders at the foot of the rock
	draw_circle(Vector2(120, -2), 16, rock_color.darkened(0.1))
	draw_circle(Vector2(108, -6), 10, rock_color.lightened(0.05))

	# Reeds
	for i in 7:
		var x := 132.0 + i * 9.0
		var h := 46.0 + float((i * 37) % 23)
		var sway := sin(_time * 1.6 + i * 0.9) * 5.0
		draw_line(Vector2(x, 4), Vector2(x + sway, -h), grass_color.darkened(0.25), 3.0, true)
		if i % 2 == 0:
			draw_line(Vector2(x + sway, -h), Vector2(x + sway * 1.1, -h - 12), Color("#7a5236"), 5.0, true)
