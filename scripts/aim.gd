extends Node2D
## Nişan noktaları ve güç halkası.

var points := PackedVector2Array()
var good := true
var power := 0.0
var origin := Vector2.ZERO
var active := false

func _draw() -> void:
	if not active:
		return
	var c := Color("#b9f6ca") if good else Color("#ff8a80")
	var n := points.size()
	for i in n:
		var k := float(i) / maxf(1.0, float(n))
		draw_circle(points[i], lerpf(6.0, 2.5, k), Color(c, lerpf(0.95, 0.2, k)))
	draw_arc(origin, 36.0, 0.0, TAU, 48, Color(1, 1, 1, 0.18), 6.0, true)
	if power > 0.0:
		var pc := Color(1.0, lerpf(1.0, 0.45, power), lerpf(0.5, 0.3, power), 0.95)
		draw_arc(origin, 36.0, -PI / 2.0, -PI / 2.0 + TAU * power, 48, pc, 6.0, true)
