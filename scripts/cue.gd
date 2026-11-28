extends Node2D
## Timing cue: a ring on the liquid where the stone will land.
## The outer ring shrinks onto the target ring; tap when they meet.

var target := Vector2.ZERO
var time_left := 0.0
var window := 0.08
var active := false

var lead := 0.6


func _draw() -> void:
	if not active:
		return
	var k := clampf(time_left / lead, 0.0, 1.0)
	var in_window := time_left <= window
	var c := Color("#ffd166") if in_window else Color(1, 1, 1, 0.9)
	draw_set_transform(target, 0.0, Vector2(1.0, 0.28))
	draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 40, Color(c, 0.9), 6.0, true)
	draw_arc(Vector2.ZERO, 34.0 + 150.0 * k, 0.0, TAU, 48, Color(c, 0.35 + 0.6 * (1.0 - k)), 5.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
