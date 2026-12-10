extends Parallax2D
## Landmarks of one scenery layer (pier, hut, castle...): single pictures that pass by now and then
## at irregular gaps, on top of a neutral base strip that tiles. Without them, a landmark painted
## into the tiling strip came back at the same spot every 720 world units (about every 2 s).
##
## Art: mk_<map>_<layer>_<n>.png (n = 1, 2, ...), transparent, drawn at the same pixel scale as the
## 1080-wide strips, bottom edge on the shore line. The base strip is bg_<map>_<layer>_base.png.
## The node does not repeat: it spawns a sprite ahead of the screen's right edge and frees it once it
## has left on the left.

const Art := preload("res://scripts/art.gd")

## Time (s) between two landmarks entering the screen, per layer. The gap is laid out in layer units
## from the layer's recent scroll speed, so landmarks come about as often early in a run as at top speed.
const GAPS := {"mid": [3.0, 5.0], "far": [6.5, 10.5]}
## The slowest the camera is taken to move when laying out gaps (world units/s, the run's start speed),
## so a still camera (menu) never packs landmarks together
const MIN_CAM_SPEED := 560.0
## How far past the screen edges sprites are spawned and freed (layer units)
const MARGIN := 80.0

var texs: Array[Texture2D] = []
var gap: Array = [4.0, 6.0]
var art_scale := 1.0
var bottom_y := 0.0
var rng := RandomNumberGenerator.new()
## Order in which the landmarks come: a shuffled bag, so each one shows once per round and the
## same one never comes back soon after itself
var _bag: Array[int] = []
var _recent: Array[int] = []
var _next_x := NAN
## Recent scroll speed of the layer (layer units/s), smoothed over a few seconds
var _speed := 0.0
var _last_left := NAN


## Textures of the map's landmarks for this layer, in file order (empty when there is no art)
static func textures(map_id: String, layer: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var n := 1
	while Art.has("mk_%s_%s_%d" % [map_id, layer, n]):
		var t := Art.tex("mk_%s_%s_%d" % [map_id, layer, n])
		if t:
			out.append(t)
		n += 1
	return out


## Ids of the layer's landmark art, for prefetching
static func art_ids(map_id: String, layer: String) -> Array[String]:
	var out: Array[String] = []
	var n := 1
	while Art.has("mk_%s_%s_%d" % [map_id, layer, n]):
		out.append("mk_%s_%s_%d" % [map_id, layer, n])
		n += 1
	return out


func setup(layer: String, scroll: float, list: Array[Texture2D], px_scale: float, bottom: float, seed_value: int) -> void:
	scroll_scale = Vector2(scroll, 1.0)
	texs = list
	gap = GAPS.get(layer, gap)
	art_scale = px_scale
	bottom_y = bottom
	rng.seed = seed_value


func _process(delta: float) -> void:
	if texs.is_empty():
		return
	var inv := get_global_transform_with_canvas().affine_inverse()
	var vw := get_viewport_rect().size.x
	var left := (inv * Vector2(0, 0)).x - MARGIN
	var right := (inv * Vector2(vw, 0)).x + MARGIN
	if not is_nan(_last_left) and delta > 0.0:
		var v := maxf(0.0, left - _last_left) / delta
		_speed = lerpf(_speed, v, minf(1.0, delta / 3.0))
	_last_left = left
	var speed := maxf(_speed, MIN_CAM_SPEED * scroll_scale.x)
	if is_nan(_next_x):
		# The first landmark may already stand on screen when the map shows up
		_next_x = left + rng.randf_range(0.1, 0.7) * (right - left)
	while _next_x < right:
		# The next one enters the screen a gap's time after this one does (minus its own width)
		var w := _spawn(_next_x) - _next_x
		_next_x += maxf(w + 120.0, speed * rng.randf_range(float(gap[0]), float(gap[1])))
	for c in get_children():
		var s := c as Sprite2D
		if s and s.has_meta("mark") and s.position.x + s.texture.get_width() * art_scale < left:
			s.queue_free()


## Places the next landmark with its left edge at x; returns its right edge
func _spawn(x: float) -> float:
	var idx := _pick()
	var t := texs[idx]
	var spr := Sprite2D.new()
	spr.texture = t
	spr.centered = false
	spr.scale = Vector2(art_scale, art_scale)
	spr.position = Vector2(x, bottom_y - t.get_height() * art_scale)
	spr.use_parent_material = true
	# Landmark number as in the file name (mk_<map>_<layer>_<n>), for props tied to it (biome_fx)
	spr.set_meta("mark", idx + 1)
	add_child(spr)
	return x + t.get_width() * art_scale


func _pick() -> int:
	if texs.size() == 1:
		return 0
	if _bag.is_empty():
		for i in texs.size():
			_bag.append(i)
		for k in range(_bag.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var tmp := _bag[k]
			_bag[k] = _bag[j]
			_bag[j] = tmp
		# The ones that came last do not open the new round (with 4 landmarks the same one is at
		# least 3 landmarks apart; with 2 they simply take turns)
		var keep := mini(_recent.size(), texs.size() / 2)
		for r in _recent.slice(_recent.size() - keep):
			if _bag[0] == r or (_bag.size() > 2 and _bag[1] == r):
				_bag.erase(r)
				_bag.append(r)
	var i: int = _bag.pop_front()
	_recent.append(i)
	if _recent.size() > texs.size():
		_recent.pop_front()
	return i
