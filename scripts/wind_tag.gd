extends Control
## Wind gust tag shown in the water right under the stone, where the player is already looking.
## A colored pill with chevrons sliding the way the wind blows and one short word,
## plus a row of pips under it that empties as the gust's skips run out.

const TEXT_DARK := Color("#2b2235")
const TAIL_COLOR := Color("#b9f6ca")
const HEAD_COLOR := Color("#ffd166")
const PILL := Vector2(360, 96)

## 1 = tailwind (blows right, the way the stone flies), -1 = headwind
var dir := 1
## Skips left in the gust and the gust's total, for the pips
var left := 0
var total := 5
var font: Font
## Optional overrides (the RUSH tag reuses this look): the word and the color
var word := ""
var tint := Color(0, 0, 0, 0)
## Optional art: ui_wind_tag (a blank white pill, tinted per wind)
var bg: Texture2D
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(PILL.x, PILL.y + 40.0)
	pivot_offset = size / 2.0


func color() -> Color:
	if tint.a > 0.0:
		return tint
	return TAIL_COLOR if dir > 0 else HEAD_COLOR


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta / maxf(Engine.time_scale, 0.001)
	queue_redraw()


func _draw() -> void:
	var c := color()
	var r := PILL.y / 2.0
	var rect := Rect2(Vector2.ZERO, PILL)
	# Pill: dark rim, colored body (same look as the multiplier badge)
	if bg:
		draw_texture_rect(bg, rect, false, c)
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(int(r))
		sb.set_border_width_all(6)
		sb.border_color = TEXT_DARK
		sb.anti_aliasing = true
		draw_style_box(sb, rect)
	# The art pill has a puffy top, so its body sits a little lower
	var oy := PILL.y * 0.07 if bg else 0.0
	# Chevrons on the left, sliding the way the wind blows
	var d := 1.0 if dir > 0 else -1.0
	var area := Rect2(18, 0, 110, PILL.y)
	var slide := fposmod(_t * 1.8, 1.0)
	for i in 3:
		var u := (float(i) + slide) / 3.0
		var cx := area.position.x + area.size.x * (0.5 + d * (u - 0.5) * 0.8)
		var a := sin(u * PI)
		var pts := PackedVector2Array([
			Vector2(cx - d * 11.0, PILL.y * 0.28 + oy),
			Vector2(cx + d * 11.0, PILL.y * 0.5 + oy),
			Vector2(cx - d * 11.0, PILL.y * 0.72 + oy)])
		draw_polyline(pts, Color(TEXT_DARK, a), 9.0, true)
	if font:
		var text := word if word != "" else ("TAILWIND" if dir > 0 else "HEADWIND")
		var fs := 44
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := 128.0 + (PILL.x - 128.0 - 22.0 - w) / 2.0
		draw_string(font, Vector2(x, PILL.y / 2.0 + fs * 0.36 + oy), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT_DARK)
	# Pips: one per skip of the gust, filled while it still lasts
	var gap := 30.0
	var x0 := PILL.x / 2.0 - gap * (total - 1) / 2.0
	for i in total:
		var p := Vector2(x0 + gap * i, PILL.y + 22.0)
		draw_circle(p, 10.0, TEXT_DARK)
		if i < left:
			draw_circle(p, 6.0, c)
