extends Control
## Screen-space wind streaks shown during the long flight, a RUSH and wind gusts.
## Uses art fx_wind_streaks.png (white, tinted and scrolled) or draws simple streak lines.

var tex: Texture2D
## Optional streaks used during a RUSH (art fx_rush_streaks) while use_rush is on
var rush_tex: Texture2D
var use_rush := false
var intensity := 0.0
## 1 = streaks fly left (the stone rushing through the air), negative = they fly right
var direction := 1.0
## Screen y the streak band is centered on (a gust centers it on the stone); negative = mid screen
var band_center := -1.0
## Streak color (a gust tints them with its own color)
var tint := Color.WHITE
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
	# One soft band through the middle of the screen (or around the stone), kept away from the HUD at the top
	var band_h := h * 0.36
	var band_top := h * 0.38
	if band_center >= 0.0:
		band_h = h * 0.26
		band_top = clampf(band_center - band_h * 0.5, h * 0.3, h - band_h)
	var t := rush_tex if use_rush and rush_tex else tex
	if t:
		var tw := float(t.get_width())
		var th := float(t.get_height())
		var sc := band_h / th
		var step := tw * sc
		var off := fposmod(_scroll * step * 0.5, step)
		var x := -off
		while x < w:
			draw_texture_rect(t, Rect2(x, band_top, step, band_h), false, Color(tint, 0.28 * intensity))
			x += step
		return
	for l in _lines:
		var x := fposmod(l.x - _scroll * (0.6 + l.z), 1.4) - 0.2
		var a := Vector2(x * w, band_top + l.y * band_h)
		var b := a + Vector2(l.z * w, 0)
		draw_line(a, b, Color(tint, 0.45 * intensity), 7.0, true)
