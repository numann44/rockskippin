extends Node2D
## Placeholder look of a map signature event (code-drawn until the map's art arrives): a soft swell
## of the map's own liquid under the landing spot. It rises one skip ahead on the spot where the
## event starts, then glides from landing spot to landing spot while the phrase runs, and flattens
## out when it is over. It marks the spot and never covers it; it never touches gameplay.

## Swell half width and full height (px) and how fast it moves to a new spot
const HALF_W := 150.0
const HEIGHT := 44.0
const GLIDE := 9.0

var col := Color("#4fd1c5")
var target_x := 0.0
var placed := false
var _grow := 0.0
var _fade := 1.0
var _breaking := false
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if placed:
		position.x = lerpf(position.x, target_x, 1.0 - exp(-GLIDE * delta))
	if _breaking:
		_fade -= delta * 1.6
		if _fade <= 0.0:
			queue_free()
			return
	else:
		_grow = minf(1.0, _grow + delta * 1.8)
	queue_redraw()


## The phrase is over: the swell flattens and fades
func break_up() -> void:
	_breaking = true


func _draw() -> void:
	var h := HEIGHT * _ease(_grow) * _fade
	if h < 0.5:
		return
	var top := PackedVector2Array()
	var n := 28
	for i in n + 1:
		var u := -1.0 + 2.0 * float(i) / float(n)
		# A swell that leans forward a little (steeper front, like a wave about to curl)
		var s := u * 1.15 - 0.15
		var y := -h * pow(cos(clampf(s, -1.0, 1.0) * PI * 0.5), 2.0)
		y += sin(_t * 3.0 + u * 4.0) * 1.5 * _fade
		top.append(Vector2(u * HALF_W, y))
	var body := top.duplicate()
	body.append(Vector2(HALF_W, 6.0))
	body.append(Vector2(-HALF_W, 6.0))
	draw_colored_polygon(body, Color(col.lightened(0.25), 0.7 * _fade))
	var foam := Color(col.lightened(0.75), 0.95 * _fade)
	draw_polyline(top, foam, 4.5, true)


static func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)
