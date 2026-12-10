extends Control
## The mastery screen of one throwable: its name, its current look large (gently bobbing), its
## mastery title and the bar to the next level ("312 / 500 PERFECT"), then the road of its 5 looks:
## one stop per level with that level's look, the PERFECTs it needs and the gold it pays. Reached
## looks show in colour, the next one half revealed, the ones after it as dark silhouettes; the
## MASTER stop is the big one at the end. Arrows switch throwables. Opens from the menu stone card.
##
## The road starts with the base look. Tapping any unlocked stop (base included) picks that look for
## the throwable: it is saved (progress.mastery_look) and drawn everywhere the throwable is drawn.
## The picked stop wears a check mark (missions_check). Looks only: levels and gold do not change.
##
## Art (all optional, plain placeholders until it arrives):
##   ui_mastery_panel (920x1160 panel behind it all), ui_mastery_stop (level stop frame, square),
##   ui_mastery_stop_master (the MASTER stop frame, square), ui_mastery_bar_frame / ui_mastery_bar_fill
##   (progress bar, wide), ui_mastery_pip_empty / ui_mastery_pip_full, ui_mastery_master_badge
##   (shared with the menu card, scripts/main.gd)

signal closed

const Mastery := preload("res://scripts/mastery.gd")
const Art := preload("res://scripts/art.gd")
const Throwables := preload("res://scripts/throwables.gd")

const INK := Color("#2b2235")
const PANEL_TEXT := Color("#4a3328")
const CREAM := Color("#f7e4c3")
const GOLD_TEXT := Color("#c98a12")
const TEAL := Color("#5bb8b0")
const NEXT_TINT := Color(0.42, 0.36, 0.5, 1.0)
const LOCK_TINT := Color(0.17, 0.13, 0.22, 0.92)
## Stops: the base look and levels 1-4 on a row, MASTER big under them in the middle
const STOP := 165.0
const GAP := 30.0
const STOP_MASTER := 300.0

var main: Node
var index := 0
var _box: Control
## The screen title (the game shows a one-time hint in its place on the first open)
var head_label: Label
var _name: Label
var _big: TextureRect
var _title: Label
var _bar: Control
var _bar_text: Label
var _stops: Control
var _back: Control
## A touch went down while this screen was up (see _input)
var _armed := false
var _prev: Control
var _next: Control
var _clock := 0.0


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.12, 0.09, 0.18, 0.72)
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

	# The panel: the name, the look, the title and the bar
	var panel_r := Rect2(80, 190, 920, 600)
	var ptex := Art.tex("ui_mastery_panel")
	if ptex:
		_box.add_child(_tex_rect(ptex, panel_r))
	else:
		_box.add_child(_panel(panel_r, Color(CREAM, 0.96), INK, 7, 48))
	_name = main._label(56, PANEL_TEXT, false)
	_name.position = Vector2(80, 228)
	_name.size = Vector2(920, 80)
	_box.add_child(_name)
	_big = TextureRect.new()
	_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.position = Vector2(540 - 190, 280)
	_big.size = Vector2(380, 300)
	_big.pivot_offset = _big.size / 2.0
	_box.add_child(_big)
	_title = main._label(50, PANEL_TEXT, false)
	_title.position = Vector2(80, 585)
	_title.size = Vector2(920, 70)
	_box.add_child(_title)
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.position = Vector2(230, 668)
	_bar.size = Vector2(620, 52)
	_bar.set_meta("frac", 0.0)
	_bar.draw.connect(_draw_bar.bind(_bar))
	_box.add_child(_bar)
	_bar_text = main._label(34, Color.WHITE)
	_bar_text.position = _bar.position
	_bar_text.size = _bar.size
	_box.add_child(_bar_text)

	# The road of looks
	_stops = Control.new()
	_stops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stops.position = Vector2(0, 830)
	_stops.size = Vector2(1080, 700)
	_stops.draw.connect(_draw_road)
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
	_prev.position = Vector2(20, 430)
	_prev.size = Vector2(110, 110)
	_box.add_child(_prev)
	_next = main._button("ui_button_next", ">", 110)
	_next.position = Vector2(950, 430)
	_next.size = Vector2(110, 110)
	_box.add_child(_next)


func open(thr_index: int) -> void:
	index = thr_index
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
	_big.texture = Art.tex(Mastery.art_id(tid, main.progress.look_level(tid) if own else lv))
	_big.self_modulate = Color.WHITE if own else LOCK_TINT
	_title.text = Mastery.title(lv) if lv > 0 else "NEW"
	if lv >= Mastery.MAX:
		_bar.set_meta("frac", 1.0)
		_bar_text.text = "%d PERFECT" % per
	else:
		_bar.set_meta("frac", Mastery.frac(per))
		_bar_text.text = "%d / %d PERFECT" % [per, Mastery.next_at(lv)]
	_bar.queue_redraw()
	_fill_stops(tid, lv, own)


## Stop n: 0 is the base look, 1-4 the levels, 5 MASTER (in _stops coordinates)
func _stop_rect(n: int) -> Rect2:
	if n >= Mastery.MAX:
		return Rect2(540 - STOP_MASTER / 2.0, 370, STOP_MASTER, STOP_MASTER)
	var w := 5 * STOP + 4 * GAP
	return Rect2((1080 - w) / 2.0 + n * (STOP + GAP), 20, STOP, STOP)


func _fill_stops(tid: String, lv: int, own: bool) -> void:
	for c in _stops.get_children():
		_stops.remove_child(c)
		c.queue_free()
	_stops.set_meta("lv", lv)
	_stops.queue_redraw()
	var picked: int = main.progress.look_level(tid) if own else -1
	for n in range(0, Mastery.MAX + 1):
		var r := _stop_rect(n)
		var master := n >= Mastery.MAX
		var reached := own and n <= lv
		var frame := Art.tex("ui_mastery_stop_master" if master else "ui_mastery_stop")
		if frame:
			_stops.add_child(_tex_rect(frame, r))
		else:
			var fill := Color(CREAM, 0.96) if reached else Color(CREAM, 0.55)
			_stops.add_child(_panel(r, fill, INK, 7 if master else 6, 46 if master else 34))
		# The look of this level (its own art when it exists, else the closest earlier one)
		var pic := _tex_rect_fit(Art.tex(Mastery.art_id(tid, n)), r.grow(-r.size.x * 0.1))
		if not reached:
			pic.self_modulate = NEXT_TINT if (own and n == lv + 1) else LOCK_TINT
		_stops.add_child(pic)
		if n == picked:
			_stops.add_child(_check(r))
		if not reached and not (own and n == lv + 1):
			var q: Label = main._label(int(r.size.x * 0.32), Color(1, 1, 1, 0.9))
			q.text = "?"
			q.position = r.position
			q.size = r.size
			_stops.add_child(q)
		# Level caption on the frame, the PERFECTs it needs and its gold under it
		var cap: Label = main._label(44 if master else 34, Color.WHITE)
		cap.text = "MASTER" if master else ("BASE" if n == 0 else str(n))
		cap.position = Vector2(r.position.x - 40, r.position.y - (40 if master else 30))
		cap.size = Vector2(r.size.x + 80, 56)
		_stops.add_child(cap)
		if n == 0:
			continue
		var need: Label = main._label(30, Color(1, 1, 1, 0.85))
		need.text = "%d PERFECT" % int(Mastery.LEVELS[n - 1])
		need.position = Vector2(r.position.x - 40, r.end.y + 4)
		need.size = Vector2(r.size.x + 80, 42)
		_stops.add_child(need)
		var g := HBoxContainer.new()
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.alignment = BoxContainer.ALIGNMENT_CENTER
		g.add_theme_constant_override("separation", 6)
		g.position = Vector2(r.position.x - 40, r.end.y + 44)
		g.size = Vector2(r.size.x + 80, 44)
		var coin: Control = main._coin_icon(38)
		coin.custom_minimum_size = Vector2(38, 38)
		g.add_child(coin)
		var gl: Label = main._label(34, Color("#ffd166") if not reached else Color(1, 1, 1, 0.6))
		gl.text = "+%d" % int(Mastery.GOLD[n - 1]) if not reached else "DONE"
		g.add_child(gl)
		_stops.add_child(g)


## The dotted road from stop to stop, solid up to the current level
func _draw_road() -> void:
	var lv := int(_stops.get_meta("lv", 0))
	var pts := []
	for n in range(0, Mastery.MAX + 1):
		pts.append(_stop_rect(n).get_center())
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var done := i + 1 <= lv
		var col := Color("#ffd166") if done else Color(1, 1, 1, 0.45)
		if i == pts.size() - 2:
			# From stop 4 round the right side down to MASTER
			var c1 := Vector2(1035, a.y)
			var c2 := Vector2(1035, b.y)
			_dots(a, c1, col, done)
			_dots(c1, c2, col, done)
			_dots(c2, b, col, done)
		else:
			_dots(a, b, col, done)


func _dots(a: Vector2, b: Vector2, col: Color, solid: bool) -> void:
	if solid:
		_stops.draw_line(a, b, INK, 16.0, true)
		_stops.draw_line(a, b, col, 9.0, true)
		return
	var n := int(a.distance_to(b) / 30.0)
	for k in range(1, n):
		_stops.draw_circle(a.lerp(b, float(k) / n), 6.0, col)


func _draw_bar(c: Control) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	var frac := float(c.get_meta("frac", 0.0))
	# Keep the drawn textures alive past this call (freed right after drawing they render white)
	if not c.has_meta("keep"):
		c.set_meta("keep", [Art.tex("ui_mastery_bar_frame"), Art.tex("ui_mastery_bar_fill")])
	var frame := Art.tex("ui_mastery_bar_frame")
	var fill := Art.tex("ui_mastery_bar_fill")
	if frame:
		c.draw_texture_rect(frame, r, false)
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(INK, 0.35)
		sb.border_color = INK
		sb.set_border_width_all(5)
		sb.set_corner_radius_all(int(r.size.y / 2))
		c.draw_style_box(sb, r)
	if frac <= 0.0:
		return
	var fr := Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * frac), r.size.y))
	if fill:
		var src := Rect2(0, 0, fill.get_width() * fr.size.x / r.size.x, fill.get_height())
		c.draw_texture_rect_region(fill, fr, src)
	else:
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = TEAL
		sb2.border_color = INK
		sb2.set_border_width_all(5)
		sb2.set_corner_radius_all(int(r.size.y / 2))
		c.draw_style_box(sb2, fr)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	_big.position.y = 280 + sin(_clock * 2.2) * 8.0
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
		var r := _stop_rect(n)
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


func _tex_rect_fit(t: Texture2D, r: Rect2) -> TextureRect:
	var tr := _tex_rect(t, r)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return tr
