extends Node2D
## The thrown object. Uses art/throwables/<id>_spin.png (8-frame strip) or <id>.png,
## otherwise draws a simple placeholder.

const SPIN_FRAMES := 8

var rx := 22.0
var ry := 10.0
var base := Color("#8d929c")
var detail := Color("#c4c8cf")
var spin_speed := 0.0
var display_size := 88.0
var tex_side: Texture2D
var tex_spin: Texture2D
var _phase := 0.0


func setup(cfg: Dictionary, side: Texture2D, spin: Texture2D) -> void:
	rx = float(cfg["rx"])
	ry = float(cfg["ry"])
	base = cfg["color"]
	detail = cfg["detail"]
	tex_side = side
	tex_spin = spin
	display_size = rx * 4.2
	queue_redraw()


func _process(delta: float) -> void:
	if spin_speed != 0.0:
		_phase += delta * spin_speed
		queue_redraw()


func _draw() -> void:
	var ds := display_size
	var rect := Rect2(-ds / 2.0, -ds / 2.0, ds, ds)
	if tex_spin:
		var frame := int(fposmod(_phase, TAU) / TAU * SPIN_FRAMES) % SPIN_FRAMES
		var fw := tex_spin.get_width() / float(SPIN_FRAMES)
		draw_texture_rect_region(tex_spin, rect, Rect2(frame * fw, 0, fw, tex_spin.get_height()))
	elif tex_side:
		draw_texture_rect(tex_side, rect, false)
	else:
		var s := 1.7
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, ry / rx))
		draw_circle(Vector2.ZERO, rx * s + 4.0, base.darkened(0.6))
		draw_circle(Vector2.ZERO, rx * s, base)
		draw_circle(Vector2(-rx * 0.3, -rx * 0.4), rx * s * 0.45, detail)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
