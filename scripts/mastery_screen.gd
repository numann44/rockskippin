extends Control
## The mastery screen of one throwable: its name and its picked look large (gently bobbing) over
## the lake, a hop trail showing the way to the next level ("612 / 1000 PERFECT"), then its looks
## as a path of stepping stones across the water: the base look, levels 1-4, and the big carved
## MASTER stone at the end, joined by hop trails (gold up to the current level). Every step shows
## its look in full colour, so the player sees what each level will look like; steps not reached
## yet stand on the locked step art with a small padlock beside their level number.
## Arrows switch throwables. Opens from the menu stone card.
##
## Tapping any reached step (base included) picks that look for the throwable: it is saved
## (progress.mastery_look) and drawn everywhere the throwable is drawn. The picked step stands in
## a gold ring (ui_mastery_step_picked) and wears a check mark (missions_check). Looks only: levels
## and gold do not change.
##
## Art (mastery ui v2, all optional: plain shapes stand in until it is there):
##   ui_mastery_step (reached step, 420x240), ui_mastery_step_locked (not reached, same canvas),
##   ui_mastery_step_picked (gold ring on the water, 480x280), ui_mastery_master_step (760x420),
##   ui_mastery_hop (one gold hop arc, 180x90; drawn grey for hops not done yet)

signal closed

const Num := preload("res://scripts/num.gd")
const Mastery := preload("res://scripts/mastery.gd")
const Art := preload("res://scripts/art.gd")
const Throwables := preload("res://scripts/throwables.gd")

const INK := Color("#2b2235")
const PANEL_TEXT := Color("#4a3328")
const CREAM := Color("#f7e4c3")
const GOLD_TEXT := Color("#c98a12")
const TEAL := Color("#5bb8b0")
## A small padlock beside the level number of each step not reached yet (false: the locked step art is
## the only cue)
var lock_marks := true
## Path of steps (in _stops coordinates): where each step's top face centre is, base first,
## MASTER last. The look stands on that point.
const STEP_AT := [Vector2(150, 110), Vector2(420, 240), Vector2(700, 150), Vector2(930, 330),
		Vector2(670, 510), Vector2(340, 640)]
const STEP_W := 220.0
const MASTER_W := 400.0
## Point on each art canvas that is the top face centre (canvas pixels)
const STEP_FACE := Vector2(210, 108)
const MASTER_FACE := Vector2(380, 196)
const RING_FACE := Vector2(240, 136)
const LOOK := 170.0
## Top of the big look (it bobs around this)
const BIG_Y := 150.0
## The big look is fitted by what is drawn on it, in a box this far below BIG_Y (centred where the
## full 480x380 canvas used to be centred)
const BIG_DY := 85.0
const LOOK_MASTER := 250.0
## Hops on the progress trail under the name
const TRAIL_HOPS := 10

## How close a step's "5,000 PERFECT +200" line may come to the screen's side (it touched the
## edge on short phones before, user 2026-12-16)
const EDGE_MARGIN := 48.0

var main: Node
var index := 0
var _box: Control
## The screen title (the game shows a one-time hint in its place on the first open)
var head_label: Label
var _name: Label
var _big: TextureRect
var _trail: Control
var _bar_text: Label
var _stops: Control
var _back: Control
## A touch went down while this screen was up (see _input)
var _armed := false
var _prev: Control
var _next: Control
var _clock := 0.0
## Taller screens than 1920: everything under the title moves down by _dy and the path of steps
## stretches by _spread, so the screen stays balanced (no empty band at the bottom)
var _dy := 0.0
var _spread := 1.0


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Light: the steps stand in the map's own water behind the screen
	shade.color = Color(0.12, 0.09, 0.18, 0.4)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._anchor(_box, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-540, -850, 540, 850))
	add_child(_box)
	head_label = main._label(84, Color.WHITE)
	head_label.text = "MASTERY"
	main._anchor(head_label, Vector4(0, 0, 1, 0), Vector4(0, 50, 0, 160))
	_box.add_child(head_label)

	# The name, the picked look large, and the hop trail to the next level (no panel behind)
	_big = TextureRect.new()
	_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Fitted by what is drawn on the picture (main.drawn_tex), so every throwable shows the same size
	_big.position = Vector2(540 - 160, BIG_Y + BIG_DY)
	_big.size = Vector2(320, 210)
	_big.pivot_offset = _big.size / 2.0
	_box.add_child(_big)
	_name = main._label(64, Color.WHITE)
	_name.position = Vector2(80, 520)
	_name.size = Vector2(920, 90)
	_box.add_child(_name)
	_trail = Control.new()
	_trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trail.position = Vector2(170, 612)
	_trail.size = Vector2(740, 80)
	_box.add_child(_trail)
	_bar_text = main._label(40, Color.WHITE)
	_bar_text.position = Vector2(80, 690)
	_bar_text.size = Vector2(920, 60)
	_box.add_child(_bar_text)

	# The stepping stones
	_stops = Control.new()
	_stops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stops.position = Vector2(0, 780)
	_stops.size = Vector2(1080, 900)
	_box.add_child(_stops)

	var has_back := Art.tex("ui_button_back") != null
	_back = main._button("ui_button_back" if has_back else "ui_button_next", "<", 120)
	if _back is TextureRect and not has_back:
		(_back as TextureRect).flip_h = true
	var pad: float = main.top_pad()
	main._anchor(_back, Vector4(0, 0, 0, 0), Vector4(30, 40 + pad, 150, 160 + pad))
	add_child(_back)
	_prev = main._button("ui_button_next", "<", 110)
	if _prev is TextureRect:
		(_prev as TextureRect).flip_h = true
	_prev.position = Vector2(20, BIG_Y + 135)
	_prev.size = Vector2(110, 110)
	_box.add_child(_prev)
	_next = main._button("ui_button_next", ">", 110)
	_next.position = Vector2(950, BIG_Y + 135)
	_next.size = Vector2(110, 110)
	_box.add_child(_next)


func open(thr_index: int) -> void:
	index = thr_index
	_layout()
	refresh()
	_armed = false


func _thr() -> Dictionary:
	return Throwables.all()[index]


func refresh() -> void:
	var t := _thr()
	var tid := String(t["id"])
	var per := int(main.progress.throwable_perfects.get(tid, 0))
	var lv := Mastery.level(per)
	var own: bool = main.is_owned(t)
	_name.text = String(t["name"])
	_big.texture = main.drawn_tex(Art.tex(Mastery.art_id(tid, main.progress.look_level(tid) if own else lv)))
	var frac := 1.0 if lv >= Mastery.MAX else Mastery.frac(per)
	if lv >= Mastery.MAX:
		_bar_text.text = Loc.f("{n} PERFECT", {"n": Num.fmt(per)})
	else:
		_bar_text.text = Loc.f("{n} / {all} PERFECT", {"n": Num.fmt(per), "all": Num.fmt(Mastery.next_at(lv))})
	_fill_trail(frac if own else 0.0)
	_fill_stops(tid, lv, own)


func _layout() -> void:
	var extra := maxf(0.0, get_viewport_rect().size.y - 1920.0) * 0.5
	_dy = extra * 0.35
	_spread = 1.0 + extra / 900.0
	_name.position.y = 520 + _dy
	_trail.position.y = 612 + _dy
	_bar_text.position.y = 690 + _dy
	_stops.position.y = 780 + _dy
	_prev.position.y = BIG_Y + 135 + _dy
	_next.position.y = BIG_Y + 135 + _dy


## Where step n's top face centre is (in _stops coordinates)
func _at(n: int) -> Vector2:
	var p: Vector2 = STEP_AT[n]
	return Vector2(p.x, p.y * _spread)


## Step n: 0 is the base look, 1-4 the levels, 5 MASTER: the rect its art is drawn in
func _step_rect(n: int) -> Rect2:
	var master := n >= Mastery.MAX
	var tex := Art.tex("ui_mastery_master_step" if master else "ui_mastery_step")
	var canvas := Vector2(760, 420) if master else Vector2(420, 240)
	if tex:
		canvas = Vector2(tex.get_width(), tex.get_height())
	var sc := (MASTER_W if master else STEP_W) / canvas.x
	var face: Vector2 = MASTER_FACE if master else STEP_FACE
	return Rect2(_at(n) - face * sc, canvas * sc)


## Where a tap picks step n (in _stops coordinates): the step and the look standing on it
## The free stretch of a line (y0..y1) around x, between the steps and looks other than step n
func _free_span(n: int, y0: float, y1: float, x: float) -> Vector2:
	var lo := EDGE_MARGIN
	var hi := _stops.size.x - EDGE_MARGIN
	for m in range(0, Mastery.MAX + 1):
		if m == n:
			continue
		var p: Vector2 = _at(m)
		var ls := LOOK_MASTER if m >= Mastery.MAX else LOOK
		var sw := MASTER_W if m >= Mastery.MAX else STEP_W
		# The step's stone (its oval, as drawn without art) and the look standing on it
		for r in [Rect2(p.x - sw / 2.0, p.y - sw * 0.14, sw, sw * 0.34), Rect2(p.x - ls / 2.0, p.y - ls * 0.82, ls, ls)]:
			if r.position.y < y1 and r.end.y > y0:
				if r.end.x <= x:
					lo = maxf(lo, r.end.x + 6.0)
				elif r.position.x >= x:
					hi = minf(hi, r.position.x - 6.0)
	return Vector2(lo, hi)


func _step_hit(n: int) -> Rect2:
	var w := (MASTER_W if n >= Mastery.MAX else STEP_W) + 20.0
	var p: Vector2 = _at(n)
	return Rect2(p.x - w / 2.0, p.y - 170.0, w, 250.0)


func _fill_stops(tid: String, lv: int, own: bool) -> void:
	for c in _stops.get_children():
		_stops.remove_child(c)
		c.queue_free()
	var picked: int = main.progress.look_level(tid) if own else -1
	# Hop trails first, so the steps sit on top of their ends
	for i in range(Mastery.MAX):
		_hop_link(_at(i), _at(i + 1), own and i + 1 <= lv, i + 1 == Mastery.MAX)
	for n in range(0, Mastery.MAX + 1):
		var master := n >= Mastery.MAX
		var reached := own and n <= lv
		var p: Vector2 = _at(n)
		var r := _step_rect(n)
		if n == picked:
			var ring := Art.tex("ui_mastery_step_picked")
			if ring:
				# Same scale as a step's art, a bit bigger round the MASTER stone
				var sc := (STEP_W / 420.0) * (1.75 if master else 1.0)
				var rs := Vector2(ring.get_width(), ring.get_height()) * sc
				var rr := _tex_rect(ring, Rect2(p + Vector2(0, 14) - RING_FACE * sc, rs))
				# The level caption is written over the ring's lower edge on purpose (layout checks
				# leave the pair alone)
				rr.set_meta("fit_ignore", true)
				_stops.add_child(rr)
			else:
				_stops.add_child(_oval(Rect2(p.x - 135, p.y - 30, 270, 90), Color("#ffd166"), 14.0))
		var art_id := "ui_mastery_master_step" if master else ("ui_mastery_step" if reached else "ui_mastery_step_locked")
		var tex := Art.tex(art_id)
		if tex == null and not master:
			tex = Art.tex("ui_mastery_step")
		if tex:
			var sr := _tex_rect(tex, r)
			if master and not reached:
				sr.self_modulate = Color(0.78, 0.8, 0.88)
			_stops.add_child(sr)
		else:
			var w := MASTER_W if master else STEP_W
			_stops.add_child(_oval(Rect2(p.x - w / 2.0, p.y - w * 0.14, w, w * 0.34), Color("#8d8a86") if reached else Color("#5d6878"), 0.0))
		# The look of this level (its own art when it exists, else the closest earlier one)
		var ls := LOOK_MASTER if master else LOOK
		var lr := Rect2(p.x - ls / 2.0, p.y - ls * 0.82, ls, ls)
		var pic := _look_on_stop(Art.tex(Mastery.art_id(tid, n)), p, ls)
		_stops.add_child(pic)
		if n == picked:
			_stops.add_child(_check(lr))
		# Level caption under the step; steps not reached also say what they need and pay
		var below := p.y + (r.end.y - p.y) * 0.62
		var cap: Label = main._label(44 if master else 38, Color("#ffd166") if master else Color.WHITE)
		cap.text = "MASTER" if master else ("BASE" if n == 0 else str(n))
		cap.position = Vector2(p.x - 160, below)
		cap.size = Vector2(320, 54)
		# A word reaching lower than English capitals goes up as far, clear of the line under it
		cap.set("ink_down", 0.06)
		cap.set("lift_room", 12.0)
		if n == 0:
			# BASE: a longer word stays clear of the first hop arc leaving this step
			var dir := (_at(1) - p).normalized()
			var arc_x := p.x + dir.x * (_oval_reach(Vector2(STEP_W * 0.5, STEP_W * 0.2), dir) + 8.0)
			if dir.x > 0.0:
				cap.set("max_w", 2.0 * (arc_x - p.x) - 12.0)
		_stops.add_child(cap)
		if not reached and lock_marks:
			# A small padlock just right of the level number, clear of the look
			var ld := 46.0 if master else 40.0
			var lk: Control = main.call("_lock_icon", ld)
			# The padlock keeps the English gap to the word, whatever its length
			var cf: Font = cap.get_theme_font("font")
			var cfs := cap.get_theme_font_size("font_size")
			var grow := (cf.get_string_size(cap.atr(cap.text), HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x - cf.get_string_size(cap.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x) / 2.0
			lk.position = Vector2(p.x + (92.0 if master else (66.0 if n == 0 else 24.0)) + grow, below + 54 / 2.0 - ld / 2.0 - 2.0)
			lk.rotation = 0.12
			_stops.add_child(lk)
		if n == 0 or reached:
			continue
		var need: Label = main._label(30, Color(1, 1, 1, 0.9))
		need.text = Loc.f("{n} PERFECT", {"n": Num.fmt(int(Mastery.LEVELS[n - 1]))}) + " "
		need.set("english", "%s PERFECT " % Num.fmt(int(Mastery.LEVELS[n - 1])))
		need.set("ink_room", 50.0)
		# The hop arcs pass close over the line and the MASTER word sits close above the last one:
		# a script whose marks reach higher than English capitals has its line that much lower
		var drop := 0.0
		if Loc.lang != "en":
			var top_tr := Loc.ink_span(need.atr(need.text), 30).x
			var top_en := Loc.ink_span(String(need.get("english")), 30).x
			drop = clampf(ceilf(top_en - top_tr - 3.0), 0.0, 12.0)
		var coin: Control = main._coin_icon(36)
		coin.custom_minimum_size = Vector2(36, 36)
		var gl: Label = main._label(32, Color("#ffd166"))
		need.set_meta("lift", -int(drop))
		gl.set_meta("lift", -int(drop))
		gl.text = Num.plus(int(Mastery.GOLD[n - 1]))
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		if p.x + 220.0 <= _stops.size.x - EDGE_MARGIN:
			# One line centred under the step: "1,000 PERFECT (coin) +50"
			row.size = Vector2(440, 44)
			row.position = Vector2(maxf(p.x - 220.0, EDGE_MARGIN), below + 50)
			if Loc.lang != "en":
				# A longer wording than the English (up to 15% wider) takes the room the other steps
				# leave free on this line: the row stays centred where the English one is when it
				# can, else slides just enough to clear them. On the right half the next step's look
				# is close on the right: there the gold ends where the English one does.
				var f: Font = need.get_theme_font("font")
				var need_w := f.get_string_size(String(need.get("english")), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
				var tr_w := f.get_string_size(need.atr(need.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
				var extras := 6.0 + 36.0 + 6.0 + f.get_string_size(gl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
				var en_w := need_w + extras
				var mid := row.position.x + 220.0
				var free := _free_span(n, row.position.y, row.position.y + 44.0, mid)
				var w := minf(minf(tr_w, need_w * 1.15) + extras, free.y - free.x)
				need.set("slack", clampf((w - extras) / need_w, 1.0, 1.15))
				w = minf(tr_w, need_w * float(need.get("slack"))) + extras
				var c := mid
				if p.x > _stops.size.x / 2.0:
					c = mid + en_w / 2.0 - w / 2.0
				c = clampf(c, free.x + w / 2.0, maxf(free.x + w / 2.0, free.y - w / 2.0))
				row.position.x = c - 220.0
			row.position.y += drop
			row.add_child(need)
			row.add_child(coin)
			row.add_child(gl)
			_stops.add_child(row)
		else:
			# A step at the right edge: the need over the gold, centred under the step, so the line
			# neither reaches the screen's edge nor runs into the next step's look on short phones
			var w := 300.0
			var col := VBoxContainer.new()
			col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_theme_constant_override("separation", 0)
			col.size = Vector2(w, 88)
			# Here a hop arc passes close under the need as well: no room to move, the letters
			# stay inside a tighter line instead
			col.position = Vector2(minf(p.x - w / 2.0, _stops.size.x - EDGE_MARGIN - w), below + 46)
			need.set_meta("lift", 0)
			gl.set_meta("lift", 0)
			need.set("ink_room", 40.0)
			if Loc.lang != "en":
				var nf: Font = need.get_theme_font("font")
				var nw := nf.get_string_size(String(need.get("english")).strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
				need.set("slack", clampf((w - 16.0) / nw, 1.0, 1.15))
			need.text = need.text.strip_edges()
			need.custom_minimum_size = Vector2(w, 44)
			col.add_child(need)
			row.custom_minimum_size = Vector2(w, 44)
			row.add_child(coin)
			row.add_child(gl)
			col.add_child(row)
			_stops.add_child(col)


## Hop arcs from one step to the next: gold when that level is reached, grey before
func _hop_link(a: Vector2, b: Vector2, done: bool, to_master: bool) -> void:
	var dir := (b - a).normalized()
	# Leave each stone at its oval's edge (wide and flat: far sideways, close up and down)
	var ea := Vector2(STEP_W * 0.5, STEP_W * 0.2)
	var eb := Vector2(MASTER_W * 0.5, MASTER_W * 0.2) if to_master else ea
	var start := a + dir * (_oval_reach(ea, dir) + 8.0) + Vector2(0, -6)
	var end := b - dir * (_oval_reach(eb, dir) + 8.0) + Vector2(0, -6)
	if start.x > end.x:
		# Arcs always bulge upwards: lay them out left to right
		var t := start
		start = end
		end = t
	var length := start.distance_to(end)
	var n := maxi(1, int(round(length / 85.0)))
	var step := length / n
	var ang := (end - start).angle()
	for k in n:
		var c := start.lerp(end, (k + 0.5) / n)
		_stops.add_child(_hop(c, step, ang, done))


## Distance from an oval's centre to its edge in direction dir (radii e)
func _oval_reach(e: Vector2, dir: Vector2) -> float:
	return 1.0 / sqrt(pow(dir.x / e.x, 2) + pow(dir.y / e.y, 2))


## One hop arc centred on c, w wide, turned by ang
func _hop(c: Vector2, w: float, ang: float, done: bool) -> Control:
	var tex := Art.tex("ui_mastery_hop")
	var h := w * 0.5
	var r := Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h))
	var node: Control
	if tex:
		node = _tex_rect(tex, r)
		# A thin dotted trail: an accent may graze it (layout checks allow a few pixels)
		node.set_meta("fit_decor", true)
		if not done:
			node.material = _grey_material()
	else:
		node = Control.new()
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.position = r.position
		node.size = r.size
		var col := Color("#ffd166") if done else Color(0.86, 0.86, 0.9, 0.7)
		node.draw.connect(func() -> void:
			node.draw_arc(Vector2(w / 2.0, h), w * 0.42, PI * 1.1, PI * 1.9, 12, col, 7.0, true))
	node.pivot_offset = r.size / 2.0
	node.rotation = ang
	return node


## The hop trail under the name: TRAIL_HOPS arcs, gold up to frac
func _fill_trail(frac: float) -> void:
	for c in _trail.get_children():
		_trail.remove_child(c)
		c.queue_free()
	var w := _trail.size.x / TRAIL_HOPS
	var gold := int(floor(frac * TRAIL_HOPS + 0.0001))
	for k in TRAIL_HOPS:
		_trail.add_child(_hop(Vector2(w * (k + 0.5), _trail.size.y * 0.55), w, 0.0, k < gold))


var _grey: ShaderMaterial
## Pale grey version of the gold hop art (hops not done yet)
func _grey_material() -> ShaderMaterial:
	if _grey == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(mix(c.rgb, vec3(l), 0.9) * 1.12, c.a * 0.75);
}"""
		_grey = ShaderMaterial.new()
		_grey.shader = sh
	return _grey


func _oval(r: Rect2, col: Color, ring: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = r.position
	c.size = r.size
	c.draw.connect(func() -> void:
		var pts := PackedVector2Array()
		for k in 33:
			var a := TAU * k / 32.0
			pts.append(r.size / 2.0 + Vector2(cos(a) * r.size.x / 2.0, sin(a) * r.size.y / 2.0))
		if ring > 0.0:
			c.draw_polyline(pts, col, ring, true)
		else:
			c.draw_colored_polygon(pts, col)
			c.draw_polyline(pts, INK, 5.0, true))
	return c


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	_big.position.y = BIG_Y + BIG_DY + _dy + sin(_clock * 2.2) * 8.0
	_big.rotation = sin(_clock * 1.3) * 0.04


func _hit(c: Control, pos: Vector2) -> bool:
	return c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.index != 0:
		return
	# Only a finger that went down while this screen was up may press its buttons on release: the
	# tap that opened the screen (the menu acts on press) lifts on this screen, and the MISSIONS menu
	# button sits right under this screen's BACK, so that release used to close it straight away
	if t.pressed:
		_armed = true
		return
	if not _armed:
		return
	_armed = false
	get_viewport().set_input_as_handled()
	var pos := t.position
	if _hit(_back, pos):
		main._press(_back)
		closed.emit()
	elif _hit(_prev, pos):
		main._press(_prev)
		_step(-1)
	elif _hit(_next, pos):
		main._press(_next)
		_step(1)
	else:
		_pick_at(pos)


## A tap on an unlocked stop picks that look for the throwable
func _pick_at(pos: Vector2) -> void:
	var t := _thr()
	if not main.is_owned(t):
		return
	var tid := String(t["id"])
	var lv: int = main.progress.mastery_level(tid)
	for n in range(0, lv + 1):
		var r := _step_hit(n)
		var g := Rect2(_stops.get_global_transform() * r.position, r.size * _stops.get_global_transform().get_scale())
		if not g.has_point(pos):
			continue
		if n == main.progress.look_level(tid):
			return
		main.progress.pick_look(tid, n)
		main._save()
		main._play("click")
		refresh()
		_big.scale = Vector2(0.8, 0.8)
		create_tween().tween_property(_big, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return


## The check mark on the picked stop, on its top right corner
func _check(r: Rect2) -> Control:
	var d := r.size.x * 0.36
	var cr := Rect2(r.end.x - d * 0.75, r.position.y - d * 0.25, d, d)
	var tex := Art.tex("missions_check")
	if tex:
		return _tex_rect_fit(tex, cr)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = cr.position
	c.size = cr.size
	c.draw.connect(func() -> void:
		c.draw_circle(cr.size / 2.0, d / 2.0, INK)
		c.draw_circle(cr.size / 2.0, d / 2.0 - 5.0, Color("#57cc99"))
		c.draw_polyline(PackedVector2Array([Vector2(d * 0.28, d * 0.52), Vector2(d * 0.44, d * 0.68), Vector2(d * 0.74, d * 0.34)]), Color.WHITE, 7.0, true))
	return c


func _step(d: int) -> void:
	index = posmod(index + d, Throwables.all().size())
	refresh()
	_big.scale = Vector2(0.7, 0.7)
	create_tween().tween_property(_big, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _panel(r: Rect2, fill: Color, border: Color, bw: int, radius: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _tex_rect(t: Texture2D, r: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = r.position
	tr.size = r.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## A look standing on its step: fitted by what is drawn on the picture (not its canvas) into one
## box, its bottom on the step, so every throwable and level sits the same way
func _look_on_stop(t: Texture2D, p: Vector2, ls: float) -> TextureRect:
	var d: Texture2D = main.drawn_tex(t)
	var box := Vector2(ls * 0.78, ls * 0.46)
	var sz := box
	if d:
		var asp := float(d.get_width()) / maxf(1.0, float(d.get_height()))
		sz = Vector2(box.x, box.x / asp) if asp >= box.x / box.y else Vector2(box.y * asp, box.y)
	var tr := _tex_rect(d, Rect2(p.x - sz.x / 2.0, p.y - ls * 0.08 - sz.y, sz.x, sz.y))
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	return tr


func _tex_rect_fit(t: Texture2D, r: Rect2) -> TextureRect:
	var tr := _tex_rect(t, r)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return tr
