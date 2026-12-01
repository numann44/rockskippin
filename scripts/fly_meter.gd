extends Node2D
## Flight meter that rides on the stone: an arc of pips over it that fills with each PERFECT
## in a row. When every pip is lit the next PERFECT launches the long flight. After one slip the
## meter is "at risk" (pips blink red): a PERFECT saves it, a second slip empties it.
## Placeholder drawing; optional art (art/ui): ui_fly_pip_empty, ui_fly_pip_full,
## ui_fly_pip_risk (square pips) and ui_fly_badge (the wing badge at the arc's end).

const TEXT_DARK := Color("#2b2235")
const FILL := Color("#7ad7ff")
const RISK := Color("#ff8a80")
const RADIUS := 66.0
const ARC_FROM := deg_to_rad(-158.0)
const ARC_TO := deg_to_rad(-42.0)

var total := 6
var filled := 0
var risk := false
var font: Font
var pip_empty: Texture2D
var pip_full: Texture2D
var pip_risk: Texture2D
var badge: Texture2D
var _t := 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta / maxf(Engine.time_scale, 0.001)
	queue_redraw()


func _draw() -> void:
	var full := filled >= total
	var blink := 0.5 + 0.5 * sin(_t * 16.0)
	for i in total:
		var a := lerpf(ARC_FROM, ARC_TO, float(i) / float(total - 1))
		var p := Vector2(cos(a), sin(a)) * RADIUS
		var on := i < filled
		var c := FILL
		if risk and on:
			c = FILL.lerp(RISK, blink)
		var tex := pip_full if on else pip_empty
		if risk and on and pip_risk:
			tex = pip_risk
		var r := 9.0 + (2.0 * (0.5 + 0.5 * sin(_t * 9.0)) if full else 0.0)
		if tex:
			draw_texture_rect(tex, Rect2(p - Vector2(r, r) * 1.6, Vector2(r, r) * 3.2), false, Color(1, 1, 1, 1) if on else Color(1, 1, 1, 0.8))
			continue
		if full:
			draw_circle(p, r + 7.0, Color(FILL, 0.35))
		draw_circle(p, r + 3.0, TEXT_DARK)
		draw_circle(p, r, c if on else Color(1, 1, 1, 0.35))
	# The badge at the arc's end says what the meter charges
	var e := Vector2(cos(ARC_TO), sin(ARC_TO)) * RADIUS + Vector2(34, -8)
	if badge:
		draw_texture_rect(badge, Rect2(e - Vector2(26, 20), Vector2(52, 40)), false)
	elif font:
		var fs := 22
		var w := font.get_string_size("FLY", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var rect := Rect2(e - Vector2(w / 2.0 + 9.0, 14.0), Vector2(w + 18.0, 28.0))
		var sb := StyleBoxFlat.new()
		sb.bg_color = RISK if risk and blink > 0.5 else FILL
		sb.set_corner_radius_all(14)
		sb.set_border_width_all(3)
		sb.border_color = TEXT_DARK
		draw_style_box(sb, rect)
		draw_string(font, Vector2(rect.position.x + 9.0, rect.position.y + 22.0), "FLY", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT_DARK)
