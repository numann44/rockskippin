extends Control
## Screen-space wind streaks shown during the long flight.
## Uses art fx_wind_streaks.png (white, tinted and scrolled) or draws simple streak lines.

var tex: Texture2D
var intensity := 0.0
## 1 = streaks fly left (the stone rushing through the air), negative = they fly right
var direction := 1.0
var _scroll := 0.0
var _lines: Array[Vector3] = []  # x, y, length (in 0..1 screen units)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 8:
		_lines.append(Vector3(randf(), randf_range(0.08, 0.92), randf_range(0.12, 0.3)))


func _process(delta: float) -> void:
	if intensity <= 0.01:
		if visible:
			visible = false
		return
	visible = true
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_scroll += real_dt * 2.2 * direction
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# One soft band through the middle of the screen, kept away from the HUD at the top
	var band_top := h * 0.38
	var band_h := h * 0.36
	if tex:
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var sc := band_h / th
		var step := tw * sc
		var off := fposmod(_scroll * step * 0.5, step)
		var x := -off
		while x < w:
			draw_texture_rect(tex, Rect2(x, band_top, step, band_h), false, Color(1, 1, 1, 0.28 * intensity))
			x += step
		return
	for l in _lines:
		var x := fposmod(l.x - _scroll * (0.6 + l.z), 1.4) - 0.2
		var a := Vector2(x * w, band_top + l.y * band_h)
		var b := a + Vector2(l.z * w, 0)
		draw_line(a, b, Color(1, 1, 1, 0.25 * intensity), 5.0, true)
