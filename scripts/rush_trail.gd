extends Node2D
## World-space RUSH looks drawn under the stone (presentation only, PREVIEW placeholders):
## style 1 = a short warm ribbon trail, 2 = three fading echoes of the stone, 3 = a soft warm aura,
## 5 = one short soft tapering trail (calmer than 1), 6 = a thin warm rim around the stone itself.

const RUSH_COLOR := Color("#ff9f1c")
const KEEP := 0.22  # seconds of path kept for the trail and echoes

var style := 1
var k := 0.0
var stone: Node2D
var _hist: Array = []  # [time, position]
var _t := 0.0
var _glow: GradientTexture2D
var _rim: GradientTexture2D


func _ready() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_glow = GradientTexture2D.new()
	_glow.gradient = g
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 128
	_glow.height = 128
	var g2 := Gradient.new()
	g2.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g2.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	_rim = GradientTexture2D.new()
	_rim.gradient = g2
	_rim.fill = GradientTexture2D.FILL_RADIAL
	_rim.fill_from = Vector2(0.5, 0.5)
	_rim.fill_to = Vector2(1.0, 0.5)
	_rim.width = 128
	_rim.height = 128


func _process(delta: float) -> void:
	if stone == null:
		return
	var dt := delta / maxf(Engine.time_scale, 0.001)
	_t += dt
	_hist.push_front([_t, stone.position + stone.vis_offset])
	while _hist.size() > 2 and _t - float(_hist.back()[0]) > KEEP:
		_hist.pop_back()
	visible = k > 0.01
	if visible:
		queue_redraw()


func _point_at(age: float) -> Vector2:
	for h in _hist:
		if _t - float(h[0]) >= age:
			return h[1]
	return _hist.back()[1] if _hist.size() > 0 else stone.position


func _draw() -> void:
	if _hist.size() < 2:
		return
	var ds: float = stone.display_size
	match style:
		1:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			for i in 10:
				var u := float(i) / 9.0
				pts.append(_point_at(u * KEEP * 0.8))
				cols.append(Color(RUSH_COLOR.lerp(Color("#ffe08a"), 1.0 - u), (1.0 - u) * 0.9 * k))
			draw_polyline_colors(pts, cols, ds * 0.32, true)
		2:
			var tex: Texture2D = stone.tex_side if stone.tex_side else stone.tex_happy
			for i in [3, 2, 1]:
				var p: Vector2 = _point_at(float(i) * 0.05)
				var a := (0.75 - 0.18 * float(i)) * k
				var r := Rect2(p - Vector2(ds, ds) * 0.5, Vector2(ds, ds))
				if tex:
					draw_texture_rect(tex, r, false, Color(1.0, 0.72, 0.4, a))
				else:
					draw_circle(p, ds * 0.4, Color(RUSH_COLOR, a))
		5:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			for i in 8:
				var u := float(i) / 7.0
				pts.append(_point_at(u * KEEP * 0.55))
				cols.append(Color(Color("#ffc46b"), (1.0 - u) * (1.0 - u) * 0.55 * k))
			draw_polyline_colors(pts, cols, ds * 0.2, true)
		6:
			var p: Vector2 = stone.position + stone.vis_offset
			var s := ds * 1.15
			draw_texture_rect(_rim, Rect2(p - Vector2(s, s * 0.8) * 0.5, Vector2(s, s * 0.8)), false, Color(Color("#ffb347"), (0.45 + 0.1 * sin(_t * 8.0)) * k))
		3:
			var p: Vector2 = stone.position + stone.vis_offset
			var s := ds * (1.9 + 0.08 * sin(_t * 9.0))
			draw_texture_rect(_glow, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(RUSH_COLOR, 0.8 * k))
