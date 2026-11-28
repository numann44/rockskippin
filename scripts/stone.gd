extends Node2D
## The thrown object. Uses art from art/ when available
## (<id>_spin.png 8-frame strip, or <id>.png), otherwise draws a placeholder.

const SPIN_FRAMES := 8
## Draw size multiplier so the stone reads well on a phone screen.
const SIZE_MULT := 1.7

var rx := 22.0
var ry := 10.0
var base := Color("#8d929c")
var detail := Color("#c4c8cf")
var wobble := 0.1
var spin_speed := 0.0
var display_size := 76.0
var tex_side: Texture2D
var tex_spin: Texture2D
var _phase := 0.0
var _body := PackedVector2Array()


func setup(cfg: Dictionary, side: Texture2D, spin: Texture2D) -> void:
	rx = float(cfg["rx"]) * SIZE_MULT
	ry = float(cfg["ry"]) * SIZE_MULT
	base = cfg["color"]
	detail = cfg["detail"]
	wobble = cfg["wobble"]
	tex_side = side
	tex_spin = spin
	display_size = maxf(rx * 3.2, 80.0)
	_build()
	queue_redraw()


func _build() -> void:
	_body = PackedVector2Array()
	var n := 28
	for i in n:
		var a := TAU * i / n
		var k := 1.0 + wobble * (0.6 * sin(a * 3.0 + 1.0) + 0.4 * sin(a * 5.0 + 2.0))
		_body.append(Vector2(cos(a) * rx * k, sin(a) * ry * k))


func _process(delta: float) -> void:
	if spin_speed != 0.0:
		_phase += delta * spin_speed
		queue_redraw()


func _transformed(sx: float, sy: float, ox: float, oy: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in _body:
		out.append(Vector2(p.x * sx + ox, p.y * sy + oy))
	return out


func _draw() -> void:
	var ds := display_size
	var rect := Rect2(-ds / 2.0, -ds / 2.0, ds, ds)
	if tex_spin:
		var frame := int(fposmod(_phase, TAU) / TAU * SPIN_FRAMES) % SPIN_FRAMES
		var fw := tex_spin.get_width() / float(SPIN_FRAMES)
		draw_texture_rect_region(tex_spin, rect, Rect2(frame * fw, 0, fw, tex_spin.get_height()))
		return
	if tex_side:
		draw_texture_rect(tex_side, rect, false)
		return

	if _body.is_empty():
		_build()
	var outline := PackedVector2Array()
	for p in _body:
		outline.append(p + p.normalized() * 4.0)
	draw_colored_polygon(outline, base.darkened(0.6))
	draw_colored_polygon(_body, base)
	draw_colored_polygon(_transformed(0.9, 0.55, 0.0, ry * 0.38), base.darkened(0.25))
	draw_colored_polygon(_transformed(0.55, 0.32, -rx * 0.15, -ry * 0.42), detail)
	# Spin glint
	var gx := sin(_phase) * rx * 0.65
	var ga := 0.45 * absf(cos(_phase))
	draw_line(Vector2(gx, -ry * 0.7), Vector2(gx * 0.85, ry * 0.4), Color(1, 1, 1, ga), 3.0, true)
