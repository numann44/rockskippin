extends Control
## A timed tag: a colored pill with an icon (or chevrons sliding the way the wind blows) and one
## short word, plus a row of dots under it, one per skip. Used for wind gusts and RUSH (dots run
## out as skips pass) and for the FLY gauge (dots fill up with each PERFECT). One dot language
## for everything that counts skips. A dot pops when it changes.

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
## Optional backing art drawn behind the tag (the FLY gauge's frame, pack 7); no pill by default
var bg: Texture2D
## Optional icon drawn instead of the chevrons (the FLY gauge's wings)
var icon: Texture2D
## Optional dot art (the FLY gauge's feathers): filled, empty and at-risk
var dot_full: Texture2D
var dot_empty: Texture2D
var dot_risk: Texture2D
## Tint the icon / dot art with the tag color (white tintable art) and mirror the icon for headwind
var icon_tint := false
var icon_flip := false
var dot_tint := false
## Dots blink red (FLY gauge at risk)
var risk := false
## Whole tag pulses (FLY gauge full: the next PERFECT takes off)
var pulse := false
var _t := 0.0
var _last_left := -1
var _pop_i := -1
var _pop_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(PILL.x, PILL.y + 44.0)
	pivot_offset = size / 2.0


func color() -> Color:
	if tint.a > 0.0:
		return tint
	return TAIL_COLOR if dir > 0 else HEAD_COLOR


func _process(delta: float) -> void:
	if not visible:
		return
	var dt := delta / maxf(Engine.time_scale, 0.001)
	_t += dt
	if left != _last_left:
		if _last_left >= 0:
			# Pop the dot that just changed (filled or used up)
			_pop_i = mini(left, _last_left)
			_pop_t = 0.3
		_last_left = left
	_pop_t = maxf(0.0, _pop_t - dt)
	scale = Vector2.ONE * (1.0 + 0.05 * sin(_t * 10.0)) if pulse else scale
	queue_redraw()


func _draw() -> void:
	var c := color()
	# No box: an icon (or sliding chevrons) and the word as free lettering, like the PERFECT grade.
	# Optional art (pack 7) only adds icons and dot tokens; the words always come from the game font.
	var oy := 0.0
	if bg:
		draw_texture_rect(bg, Rect2(Vector2.ZERO, PILL), false)
	var fs := 52
	var text := Loc.t(word if word != "" else ("TAILWIND" if dir > 0 else "HEADWIND"))
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font else 0.0
	var iw_area := 96.0
	if icon:
		iw_area = PILL.y * 0.86 * icon.get_width() / float(icon.get_height())
	var gap_iw := 12.0
	var total_w := iw_area + gap_iw + tw
	var x0 := (PILL.x - total_w) / 2.0
	if icon:
		var ih := PILL.y * 0.86
		var r := Rect2(x0, (PILL.y - ih) / 2.0 + oy, iw_area, ih)
		var flip := dir < 0 and icon_flip
		if flip:
			# Mirror around the icon's own center (headwind blows left)
			draw_set_transform(Vector2(2.0 * r.position.x + r.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(icon, r, false, c if icon_tint else Color.WHITE)
		if flip:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# Chevrons sliding the way the wind blows, tinted with a dark outline
		var d := 1.0 if dir > 0 else -1.0
		var area := Rect2(x0, 0, iw_area, PILL.y)
		var slide := fposmod(_t * 1.8, 1.0)
		for i in 3:
			var u := (float(i) + slide) / 3.0
			var cx := area.position.x + area.size.x * (0.5 + d * (u - 0.5) * 0.8)
			var a := sin(u * PI)
			var pts := PackedVector2Array([
				Vector2(cx - d * 11.0, PILL.y * 0.28),
				Vector2(cx + d * 11.0, PILL.y * 0.5),
				Vector2(cx - d * 11.0, PILL.y * 0.72)])
			draw_polyline(pts, Color(TEXT_DARK, a), 17.0, true)
			draw_polyline(pts, Color(c, a), 8.0, true)
	if font:
		var pos := Vector2(x0 + iw_area + gap_iw, PILL.y / 2.0 + fs * 0.36 + oy)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, TEXT_DARK)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
	# Dots: one per skip. Filled = still counts, hollow = used up (or not earned yet)
	# Art tokens are a little bigger than the drawn dots, so they get more room
	var gap := 44.0 if (dot_full or dot_empty) else 34.0
	var dx0 := PILL.x / 2.0 - gap * (total - 1) / 2.0
	var blink := 0.5 + 0.5 * sin(_t * 14.0)
	for i in total:
		var p := Vector2(dx0 + gap * i, PILL.y + 20.0)
		var k := 1.0 + (0.6 * _pop_t / 0.3 if i == _pop_i else 0.0)
		var on := i < left
		var tex := dot_full if on else dot_empty
		if risk and on and dot_risk:
			tex = dot_risk
		if tex:
			var ds := 38.0 * k
			draw_texture_rect(tex, Rect2(p - Vector2(ds, ds) / 2.0, Vector2(ds, ds)), false, c if dot_tint and not (risk and on and dot_risk) else Color.WHITE)
			continue
		draw_circle(p, 12.0 * k, TEXT_DARK)
		if on:
			draw_circle(p, 8.5 * k, c.lerp(Color("#ff8a80"), blink) if risk else c)
		else:
			draw_circle(p, 7.0 * k, Color(1, 1, 1, 0.3))
