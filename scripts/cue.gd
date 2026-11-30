extends Node2D
## Timing cue on the liquid where the stone will land:
## a fixed target ring plus an approach ring that shrinks onto it exactly at touchdown.
## Also draws the stone's shadow on the surface so the player can read its height.

const SHOW_TIME := 0.55
## Lead time actually used (main.gd may shorten it a little)
var show_time := SHOW_TIME

var ring_tex: Texture2D
var target := Vector2.ZERO
var time_left := 0.0
var perfect_window := 0.05
## 0 = base PERFECT window, 1 = narrowest: the target ring shrinks a little as the window narrows
var tightness := 0.0
var active := false
var shadow_x := 0.0
var shadow_height := 0.0
var show_shadow := false
var tint := Color.WHITE
## True while the stone is heavy: the ring turns red
var danger := false
## Set (alpha > 0) on a rhythm break: the ring shows in this color from takeoff
var special := Color(0, 0, 0, 0)


func _ring(center: Vector2, width: float, color: Color, thickness: float) -> void:
	if ring_tex:
		var h := width * ring_tex.get_height() / float(ring_tex.get_width())
		draw_texture_rect(ring_tex, Rect2(center.x - width / 2.0, center.y - h / 2.0, width, h), false, color)
	else:
		draw_set_transform(center, 0.0, Vector2(1.0, 0.25))
		draw_arc(Vector2.ZERO, width / 2.0, 0.0, TAU, 48, color, thickness / 0.25 * 0.5, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	if show_shadow:
		var k := clampf(1.0 - shadow_height / 220.0, 0.2, 1.0)
		draw_set_transform(Vector2(shadow_x, 2.0), 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 40.0 * k, Color(0, 0, 0, 0.22 * k))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not active:
		return
	var k2 := clampf(time_left / show_time, 0.0, 1.0)
	var in_window := time_left <= perfect_window
	var base := special if special.a > 0.0 else tint
	var c := Color("#ffd166") if in_window else (Color("#ff5a5f") if danger else base)
	var fade := 1.0 if special.a > 0.0 else clampf((show_time - time_left) / 0.12, 0.0, 1.0)
	var ring_w := 90.0 - 22.0 * tightness
	_ring(target, ring_w, Color(c, 0.95 * fade), 6.0)
	_ring(target, ring_w + 330.0 * k2, Color(c, (0.25 + 0.7 * (1.0 - k2)) * fade), 5.0)
