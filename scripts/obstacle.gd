extends Node2D
## One LONG or QUICK obstacle in the world (see scripts/obstacles.gd). The node sits on the water
## line at the middle of the break hop. It idles (bob, sway or hover), reacts once as the stone
## passes (swaps to its _react frame and gets a springy nudge) and is freed by main.gd once it is
## far behind the camera. It never touches gameplay.

const Obstacles := preload("res://scripts/obstacles.gd")
const Art := preload("res://scripts/art.gd")
const Album := preload("res://scripts/album.gd")
const ArtRects := preload("res://scripts/art_rects.gd")
## Longest wait (s) for the pictures loading in the background before they are loaded on the spot
const ART_WAIT := 0.25
const OUTLINE := Color("#2b2235")
## Plain placeholder colors (until the pack 9 art arrives)
const PH_FILL := Color("#b9b0c6")
const PH_SHADE := Color("#988fa8")

signal reacted(obstacle: Node2D)

var id := ""
var kind := "long"
var hang := false
## QUICK draw scale (some small critters are drawn a bit bigger, see obstacles.gd "scale")
var qscale := 0.4
var tex: Texture2D
var react_tex: Texture2D
## Optional second idle frame (art packs 15-22): idle A and B take turns (breathing, flapping, flicker)
var idle2_tex: Texture2D
var rope_tex: Texture2D
## Picture ids (idle, react, idle2, rope; "" = none). The pictures load on a background thread when
## the obstacle is made, one skip before it comes into view, so its first frame never waits for them
var art_ids := ["", "", "", ""]
var _art_loading := false
## Older obstacle art used for LONG until pack 9 arrives, with its alpha box
var fb_tex: Texture2D
var fb_box: Array = []
## The stone (to react when it passes) and the world y of the top of the screen (ropes reach it)
var stone: Node2D
var top_y := -900.0
## Where it should sit; it glides there when main.gd corrects the spot
var target_x := 0.0
var reacted_once := false
## False until main.gd first sets its spot (then it jumps there instead of gliding)
var placed := false

var _t := 0.0
var _intro := 0.0
var _react_t := 0.0
## Springs: angle (rad) and vertical offset (px)
var _ang := 0.0
var _ang_v := 0.0
var _off := 0.0
var _off_v := 0.0
var _phase := 0.0


func setup(obstacle_id: String, phase: float) -> void:
	id = obstacle_id
	# Older obstacles have their settings in obstacles.gd; album creatures take theirs from the roster
	var cfg: Dictionary = Obstacles.ALL[id] if Obstacles.ALL.has(id) else Album.obstacle_cfg(id)
	kind = cfg["kind"]
	hang = bool(cfg.get("hang", false))
	qscale = Obstacles.QUICK_SCALE * float(cfg.get("scale", 1.0))
	var names := [id, id + "_react", id + "_idle2", id + "_rope" if hang else ""]
	for i in names.size():
		art_ids[i] = names[i] if names[i] != "" and Art.has(names[i]) else ""
		if art_ids[i] != "":
			Art.request(art_ids[i])
			_art_loading = true
	if _art_loading and not Art.threaded():
		_take_art(true)
	if kind == "long" and art_ids[0] == "":
		var fb := String(cfg.get("fallback", ""))
		fb_tex = Art.tex(fb) if fb != "" else null
		fb_box = Obstacles.FALLBACK_BOX.get(fb, [])
	_phase = phase
	target_x = position.x


## Height of its highest point above the water (world units): a LONG arc must clear it
func clear_height() -> float:
	if kind != "long":
		return 0.0
	if art_ids[0] != "":
		# The art's real highest point (idle or reaction frame), never above the LONG_TOP limit
		var top := 9999.0
		for i in 3:
			if art_ids[i] != "":
				top = minf(top, _rect(art_ids[i]).position.y)
		top = maxf(Obstacles.LONG_TOP, top)
		return (Obstacles.LONG_WATERLINE - top) * Obstacles.LONG_SCALE
	if fb_tex and fb_box.size() == 4:
		var s := _fb_scale()
		return (_fb_waterline() - float(fb_box[1])) * s
	return 70.0


## Free space under it above the water (world units): a QUICK hop must stay below this
func gap_height() -> float:
	return Obstacles.QUICK_GAP


## Half its width (world units), for keeping it clear of the landing ring
func half_width() -> float:
	if kind == "long":
		return 0.45 * Obstacles.LONG_CANVAS.x * Obstacles.LONG_SCALE
	return 0.32 * Obstacles.QUICK_CANVAS.x * qscale


static var _rects := {}


## Drawn part of a picture (pixels): from the table made ahead (tools/gen_art_rects.gd); a picture
## missing from it is read back once (slow on phones: regenerate the table when art changes)
static func _rect(art_id: String) -> Rect2:
	if ArtRects.RECT.has(art_id):
		var r: Array = ArtRects.RECT[art_id]
		return Rect2(r[0], r[1], r[2], r[3])
	if not _rects.has(art_id):
		var t := Art.tex(art_id)
		var img := t.get_image() if t else null
		if img == null:
			_rects[art_id] = Rect2(0, Obstacles.LONG_TOP, 1, Obstacles.QUICK_BOTTOM - Obstacles.LONG_TOP)
		else:
			if img.is_compressed():
				img.decompress()
			_rects[art_id] = Rect2(img.get_used_rect())
	return _rects[art_id]


## Takes the pictures once their background loads are done (wait = load the rest on the spot)
func _take_art(wait: bool) -> void:
	var out: Array[Texture2D] = []
	for i in art_ids.size():
		var a: String = art_ids[i]
		var t: Texture2D = null
		if a != "":
			t = Art.take(a, wait)
			if t == null:
				return
		out.append(t)
	tex = out[0]
	react_tex = out[1]
	idle2_tex = out[2]
	rope_tex = out[3]
	_art_loading = false


## Lowest opaque row of a QUICK obstacle (idle or reaction frame), at most the QUICK_BOTTOM limit
func _art_bottom() -> float:
	if art_ids[0] == "":
		return Obstacles.QUICK_BOTTOM
	var b := 0.0
	for i in 3:
		if art_ids[i] != "":
			b = maxf(b, _rect(art_ids[i]).end.y)
	return minf(b, Obstacles.QUICK_BOTTOM)


## Height of a QUICK creature's highest drawn point above the water (world units, before its bob)
func quick_top() -> float:
	var top := Obstacles.QUICK_CANVAS.y
	for i in 3:
		if art_ids[i] != "":
			top = minf(top, _rect(art_ids[i]).position.y)
	return _lift() + (Obstacles.QUICK_CANVAS.y - top) * qscale


## How far the QUICK canvas' bottom edge sits above the water, so the art's lowest point is at QUICK_GAP
func _lift() -> float:
	return Obstacles.QUICK_GAP - (Obstacles.QUICK_CANVAS.y - _art_bottom()) * qscale


func _fb_scale() -> float:
	var w := float(fb_box[2]) - float(fb_box[0])
	var h := _fb_waterline() - float(fb_box[1])
	return minf(230.0 / w, 125.0 / h)


## The older art has no waterline: cut its bottom 12% off as if it sits in the water
func _fb_waterline() -> float:
	return float(fb_box[3]) - 0.12 * (float(fb_box[3]) - float(fb_box[1]))


func _process(delta: float) -> void:
	_t += delta
	if _art_loading:
		_take_art(_t > ART_WAIT)
	_intro = minf(1.0, _intro + delta / 0.45)
	position.x = lerpf(position.x, target_x, minf(1.0, 8.0 * delta))
	if _react_t > 0.0:
		_react_t -= delta
	if not reacted_once and stone and stone.position.x > position.x - half_width() * 0.6:
		react()
	# Springs back to rest
	_ang_v += (-70.0 * _ang - 5.0 * _ang_v) * delta
	_ang += _ang_v * delta
	_off_v += (-90.0 * _off - 9.0 * _off_v) * delta
	_off += _off_v * delta
	queue_redraw()


func react() -> void:
	reacted_once = true
	_react_t = 0.85
	if kind == "long":
		_off_v += 70.0
		_ang_v += 0.9
	elif hang:
		_ang_v -= 1.6
	else:
		_off_v -= 260.0
	reacted.emit(self)


func _draw() -> void:
	if _art_loading:
		# Still off screen, its pictures on their way (never the placeholder shape meanwhile)
		return
	var e := _intro
	var pop := 1.0 + 0.6 * (1.0 - e) * (1.0 - e)
	var a := clampf(e * 2.0, 0.0, 1.0)
	var col := Color(1, 1, 1, a)
	var face := react_tex if _react_t > 0.0 and react_tex else _idle_face()
	# Placeholders show the reaction as a small squash
	var squash := 1.0 - 0.12 * clampf(_react_t / 0.85, 0.0, 1.0) if face != react_tex and _react_t > 0.0 else 1.0
	if kind == "long":
		_draw_long(face, col, e, squash)
	elif hang:
		_draw_hang(face, col, e, squash)
	else:
		_draw_hover(face, col, e, pop, squash)


## Idle A, or A and B taking turns: flyers flap fast, the ones on the liquid breathe slowly
func _idle_face() -> Texture2D:
	if idle2_tex == null:
		return tex
	var period := 0.32 if kind == "quick" else 1.1
	return idle2_tex if fposmod(_t + _phase, period * 2.0) >= period else tex


func _draw_long(face: Texture2D, col: Color, e: float, squash: float) -> void:
	# Rises out of the water as it appears, then bobs and rocks gently
	var rise := (1.0 - e) * (1.0 - e) * 60.0
	var bob := sin(_t * 1.7 + _phase) * 2.5 + _off + rise
	var rot := sin(_t * 1.1 + _phase) * 0.025 + _ang * 0.05
	draw_set_transform(Vector2(0, bob), rot, Vector2(1.0 / squash, squash))
	if face:
		var s := Obstacles.LONG_SCALE
		var src := Rect2(0, 0, Obstacles.LONG_CANVAS.x, Obstacles.LONG_WATERLINE)
		var dst := Rect2(-src.size.x * s / 2.0, -src.size.y * s + 3.0, src.size.x * s, src.size.y * s)
		draw_texture_rect_region(face, dst, src, col)
	elif fb_tex and fb_box.size() == 4:
		var s := _fb_scale()
		var wl := _fb_waterline()
		var src := Rect2(0, 0, float(fb_tex.get_width()), wl)
		var cx := (float(fb_box[0]) + float(fb_box[2])) / 2.0
		var dst := Rect2(-cx * s, -wl * s + 3.0, src.size.x * s, wl * s)
		draw_texture_rect_region(fb_tex, dst, src, col)
	else:
		# Plain hump
		var pts := PackedVector2Array()
		for i in 17:
			var u := float(i) / 16.0
			pts.append(Vector2(lerpf(-90.0, 90.0, u), -sin(u * PI) * 64.0))
		draw_colored_polygon(pts, Color(PH_FILL, col.a))
		draw_polyline(pts, Color(OUTLINE, col.a), 5.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hang(face: Texture2D, col: Color, e: float, squash: float) -> void:
	var s := qscale
	var drop := -(1.0 - e) * (1.0 - e) * 140.0
	var canvas_h := Obstacles.QUICK_CANVAS.y * s
	var attach := Vector2(0, -canvas_h - _lift() + drop)
	var ang := sin(_t * 1.3 + _phase) * 0.035 + _ang * 0.25
	# The rope repeats up to the top of the screen (it does not swing; only the object does)
	if rope_tex:
		var rw := Obstacles.ROPE_SIZE.x * s
		var rh := Obstacles.ROPE_SIZE.y * s
		var y := attach.y - rh
		while y + rh > top_y:
			draw_texture_rect(rope_tex, Rect2(-rw / 2.0, y, rw, rh), false, col)
			y -= rh
	elif face == null:
		draw_line(Vector2(0, top_y), attach, Color(OUTLINE, col.a), 3.0, true)
	draw_set_transform(attach, ang, Vector2(1.0, squash))
	if face:
		var w := Obstacles.QUICK_CANVAS.x * s
		draw_texture_rect(face, Rect2(-w / 2.0, 0, w, canvas_h), false, col)
	else:
		# Plain line down to a round body; its bottom stays above the gap
		var body_bottom := canvas_h - (Obstacles.QUICK_CANVAS.y - Obstacles.QUICK_BOTTOM) * s
		var c := Vector2(0, body_bottom - 36.0)
		draw_line(Vector2.ZERO, c, Color(OUTLINE, col.a), 3.0, true)
		draw_circle(c, 33.0, Color(OUTLINE, col.a))
		draw_circle(c, 29.0, Color(PH_FILL, col.a))
		draw_circle(c + Vector2(8, 9), 15.0, Color(PH_SHADE, col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hover(face: Texture2D, col: Color, e: float, pop: float, squash: float) -> void:
	var s := qscale
	var bob := Vector2(sin(_t * 1.3 + _phase) * 4.0, sin(_t * 2.4 + _phase) * 5.0 + _off)
	var canvas_h := Obstacles.QUICK_CANVAS.y * s
	var mid := Vector2(0, -canvas_h * 0.5 - _lift()) + bob
	draw_set_transform(mid, _ang * 0.1, Vector2(pop, pop * squash))
	if face:
		var w := Obstacles.QUICK_CANVAS.x * s
		draw_texture_rect(face, Rect2(-w / 2.0, -canvas_h * 0.5, w, canvas_h), false, col)
	else:
		# Three plain round flyers above the gap
		var low := canvas_h * 0.5 - (Obstacles.QUICK_CANVAS.y - Obstacles.QUICK_BOTTOM) * s
		for p in [Vector2(-52, low - 22), Vector2(0, low - 64), Vector2(54, low - 30)]:
			var q: Vector2 = p + Vector2(0, sin(_t * 5.0 + p.x) * 3.0)
			draw_circle(q, 19.0, Color(OUTLINE, col.a))
			draw_circle(q, 15.0, Color(PH_FILL, col.a))
			draw_circle(q + Vector2(-8, -15), 9.0, Color(Color.WHITE, 0.55 * col.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
