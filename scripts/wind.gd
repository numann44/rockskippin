extends Control
## Screen-space wind streaks shown during the long flight.
## Uses art fx_wind_streaks.png (white, tinted and scrolled) or draws simple streak lines.

var tex: Texture2D
var intensity := 0.0
var _scroll := 0.0
var _lines: Array[Vector3] = []  # x, y, length (in 0..1 screen units)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 14:
		_lines.append(Vector3(randf(), randf_range(0.08, 0.92), randf_range(0.12, 0.3)))


func _process(delta: float) -> void:
	if intensity <= 0.01:
		if visible:
			visible = false
		return
	visible = true
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_scroll += real_dt * 2.2
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if tex:
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var sc := w / tw
		var off := fposmod(_scroll * tw * sc, tw * sc)
		var y := 0.0
		while y < h:
			for k in 2:
				draw_texture_rect(tex, Rect2(-off + k * tw * sc, y, tw * sc, th * sc), false, Color(1, 1, 1, 0.55 * intensity))
			y += th * sc
		return
	for l in _lines:
		var x := fposmod(l.x - _scroll * (0.6 + l.z), 1.4) - 0.2
		var a := Vector2(x * w, l.y * h)
		var b := a + Vector2(l.z * w, 0)
		draw_line(a, b, Color(1, 1, 1, 0.35 * intensity), 6.0, true)
