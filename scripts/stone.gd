extends Node2D
## Elle çizilen, dönerken parlayan taş.

var rx := 22.0
var ry := 10.0
var base := Color("#8d929c")
var wobble := 0.1
var spin_speed := 0.0
var _phase := 0.0
var _body := PackedVector2Array()

func setup(cfg: Dictionary) -> void:
	rx = cfg["rx"]
	ry = cfg["ry"]
	base = cfg["color"]
	wobble = cfg["wobble"]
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
	if _body.is_empty():
		_build()
	var outline := PackedVector2Array()
	for p in _body:
		outline.append(p + p.normalized() * 3.0)
	draw_colored_polygon(outline, base.darkened(0.6))
	draw_colored_polygon(_body, base)
	draw_colored_polygon(_transformed(0.9, 0.55, 0.0, ry * 0.38), base.darkened(0.25))
	draw_colored_polygon(_transformed(0.55, 0.32, -rx * 0.15, -ry * 0.42), base.lightened(0.35))
	# Dönme parıltısı
	var gx := sin(_phase) * rx * 0.65
	var ga := 0.45 * absf(cos(_phase))
	draw_line(Vector2(gx, -ry * 0.7), Vector2(gx * 0.85, ry * 0.4), Color(1, 1, 1, ga), 3.0, true)
