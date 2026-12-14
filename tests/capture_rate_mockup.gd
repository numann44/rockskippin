extends SceneTree
## Mockup of the planned RATE US card (placeholders from existing art; the game itself is not
## changed): the menu with a heart button in the bottom row, the player opening it, the heart card
## popping up (Heart stone hero bobbing, small stars around it, RATE + envelope buttons, close X),
## then the automatic moment: the stores' own rating card (plain stand-in) over a NEW BEST card.
## Needs a window; never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --fixed-fps 30 --write-movie /tmp/rate/rate.avi --script res://tests/capture_rate_mockup.gd -- --out=/tmp/rate

const Art := preload("res://scripts/art.gd")
const MissionsScript := preload("res://scripts/missions.gd")
const TEXT_DARK := Color("#2b2235")
const ROSE := Color("#f6a5b8")
const PANEL_W := 880.0
const PANEL_H := 1180.0
const HERO := 470.0

var out_dir := "user://shots"
var main: Node
var frames := 0
var layer: CanvasLayer
var finger: Control
var rate_root: Control
var panel: Control
var hero: Control
var sparks: Array[Control] = []
var btn_rate: Control
var btn_mail: Control
var btn_close: Control
var menu_rate: Control
var sys_card: Control


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 1870)
	cf.set_value("diamonds", "count", 14)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 2)
	cf.set_value("diamonds", "login_date", MissionsScript.today())
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main
	layer = CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _lbl(size: int, color: Color, outline := true) -> Label:
	return main.call("_label", size, color, outline)


func _img(id: String) -> TextureRect:
	return main.call("_image", Art.tex(id))


## Rounded placeholder block in the game's outline style
func _block(color: Color, w: float, h: float, radius := 40) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = TEXT_DARK
	sb.set_border_width_all(7)
	sb.border_width_bottom = 15
	p.add_theme_stylebox_override("panel", sb)
	p.size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _heart_shape(c: Control, center: Vector2, r: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in 64:
		var t := TAU * i / 64.0
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		pts.append(center + Vector2(x, y) * r / 16.0)
	c.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	c.draw_polyline(pts, TEXT_DARK, maxf(3.0, r * 0.12))


## Fifth round button in the menu's bottom row (teal like its neighbours, heart + small star)
func _add_menu_button() -> void:
	var xs := [-475, -265, -55, 155]
	var names := ["btn_music", "btn_sound", "btn_album", "btn_help"]
	for i in 4:
		var b: Control = main.get(names[i])
		b.offset_left = xs[i] + 10
		b.offset_right = xs[i] + 150
		b.offset_top = 1475
		b.offset_bottom = 1615
	menu_rate = _block(Color("#5bb8b0"), 140, 140, 36)
	menu_rate.anchor_left = 0.5
	menu_rate.anchor_right = 0.5
	menu_rate.offset_left = 345
	menu_rate.offset_right = 485
	menu_rate.offset_top = 1475
	menu_rate.offset_bottom = 1615
	menu_rate.pivot_offset = Vector2(70, 70)
	var ic := Control.new()
	ic.size = Vector2(140, 140)
	ic.draw.connect(func() -> void: _heart_shape(ic, Vector2(68, 70), 44, Color("#f7e4c3")))
	menu_rate.add_child(ic)
	var st := _img("ui_star_full")
	st.position = Vector2(78, 70)
	st.size = Vector2(54, 54)
	menu_rate.add_child(st)
	(main.get("btn_help") as Control).get_parent().add_child(menu_rate)


func _build_panel() -> void:
	rate_root = Control.new()
	rate_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	rate_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rate_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	rate_root.add_child(dim)
	# Card: the gift board tinted rose as a stand-in for the heart card art
	var np := NinePatchRect.new()
	np.texture = Art.tex("login_panel")
	np.patch_margin_left = 110
	np.patch_margin_right = 110
	np.patch_margin_top = 120
	np.patch_margin_bottom = 150
	np.self_modulate = Color(1.0, 0.86, 0.9)
	panel = np
	var vs := root.get_visible_rect().size
	panel.size = Vector2(PANEL_W, PANEL_H)
	panel.position = (vs - panel.size) / 2.0 + Vector2(0, 40)
	panel.pivot_offset = panel.size / 2.0
	rate_root.add_child(panel)
	# Hero: the Heart stone, big, bobbing; small stars and hearts float around it
	hero = _img("stone_heart_happy")
	hero.size = Vector2(HERO, HERO)
	hero.position = Vector2((PANEL_W - HERO) / 2.0, 150.0)
	hero.pivot_offset = hero.size / 2.0
	panel.add_child(hero)
	var spots := [Vector2(150, 230), Vector2(730, 210), Vector2(110, 520), Vector2(770, 500), Vector2(440, 120)]
	for i in spots.size():
		var s: Control
		if i % 2 == 0:
			s = _img("ui_star_full")
			s.size = Vector2(92, 92) if i != 4 else Vector2(110, 110)
		else:
			s = Control.new()
			s.size = Vector2(80, 80)
			var sc := s
			sc.draw.connect(func() -> void: _heart_shape(sc, Vector2(40, 40), 30, ROSE))
		s.position = spots[i] - s.size / 2.0
		s.pivot_offset = s.size / 2.0
		s.scale = Vector2.ZERO
		panel.add_child(s)
		sparks.append(s)
	# RATE: big rose button (heart + word)
	btn_rate = _block(Color("#ef7a92"), 600, 190, 60)
	btn_rate.position = Vector2((PANEL_W - 600.0) / 2.0, 700.0)
	var rh := Control.new()
	rh.size = Vector2(160, 180)
	rh.draw.connect(func() -> void: _heart_shape(rh, Vector2(120, 88), 46, Color("#fff3e6")))
	btn_rate.add_child(rh)
	var rl := _lbl(86, Color.WHITE)
	rl.text = "RATE"
	rl.position = Vector2(200, 18)
	rl.size = Vector2(320, 140)
	btn_rate.add_child(rl)
	panel.add_child(btn_rate)
	# Envelope: smaller teal button under it
	btn_mail = _block(Color("#5bb8b0"), 300, 150, 44)
	btn_mail.position = Vector2((PANEL_W - 300.0) / 2.0, 925.0)
	var env := Control.new()
	env.size = Vector2(300, 140)
	env.draw.connect(func() -> void:
		var r := Rect2(95, 32, 110, 76)
		env.draw_rect(r, Color("#f7e4c3"))
		env.draw_rect(r, TEXT_DARK, false, 6.0)
		env.draw_polyline(PackedVector2Array([r.position, r.position + Vector2(55, 42), r.position + Vector2(110, 0)]), TEXT_DARK, 6.0)
		_heart_shape(env, r.position + Vector2(55, 44), 15, Color("#ef7a92")))
	btn_mail.add_child(env)
	panel.add_child(btn_mail)
	# Ribbon over the top edge, X on the top-right corner
	var banner := _img("login_banner")
	banner.self_modulate = Color(1.0, 0.8, 0.86)
	banner.size = Vector2(700, 212)
	banner.position = Vector2((PANEL_W - 700.0) / 2.0, -130.0)
	var bl := _lbl(78, TEXT_DARK, false)
	bl.text = "RATE US"
	bl.set_anchors_preset(Control.PRESET_FULL_RECT)
	bl.offset_bottom = -14
	banner.add_child(bl)
	panel.add_child(banner)
	btn_close = _img("ui_button_close")
	btn_close.size = Vector2(130, 130)
	btn_close.position = Vector2(PANEL_W - 100.0, -36.0)
	panel.add_child(btn_close)
	rate_root.visible = false


## Plain stand-in for the stores' own rating card (Apple / Google draw it; it cannot be styled)
func _build_system_card() -> void:
	sys_card = Control.new()
	sys_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(sys_card)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.35)
	sys_card.add_child(dim)
	var card := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.97, 0.97, 0.98)
	sb.set_corner_radius_all(48)
	card.add_theme_stylebox_override("panel", sb)
	card.size = Vector2(780, 470)
	card.position = (root.get_visible_rect().size - card.size) / 2.0
	sys_card.add_child(card)
	var lines := [["Apple / Google rating card", 46, 90], ["★ ★ ★ ★ ★", 84, 190], ["Not Now", 44, 350]]
	for l in lines:
		var t := Label.new()
		t.text = l[0]
		t.add_theme_font_size_override("font_size", l[1])
		t.add_theme_color_override("font_color", Color(0.25, 0.45, 0.95) if l[1] != 46 else Color(0.15, 0.15, 0.18))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.position = Vector2(0, l[2])
		t.size = Vector2(780, 120)
		card.add_child(t)
	sys_card.visible = false


func _hide_popups() -> void:
	var lr: Control = main.get("login_root")
	if lr and lr.visible:
		lr.visible = false
		main.set("login_open", false)
		(main.get("menu_root") as Control).visible = true
	var mr: Control = main.get("missions_root")
	if mr and mr.visible:
		mr.closed.emit()


func _make_finger() -> void:
	finger = Control.new()
	finger.size = Vector2(110, 110)
	finger.pivot_offset = Vector2(55, 55)
	finger.draw.connect(func() -> void:
		finger.draw_circle(Vector2(55, 55), 50, Color(1, 1, 1, 0.45))
		finger.draw_arc(Vector2(55, 55), 50, 0, TAU, 40, Color(1, 1, 1, 0.9), 5.0))
	finger.visible = false
	layer.add_child(finger)


func _tap(c: Control) -> void:
	finger.global_position = c.get_global_rect().get_center() - Vector2(55, 55)
	finger.visible = true
	finger.scale = Vector2(1.2, 1.2)
	var tw := create_tween()
	tw.tween_property(finger, "scale", Vector2(0.8, 0.8), 0.12)
	tw.tween_property(finger, "scale", Vector2.ONE, 0.12)
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void: finger.visible = false)
	c.pivot_offset = c.size / 2.0
	var t2 := create_tween()
	t2.tween_property(c, "scale", Vector2(0.88, 0.88), 0.08)
	t2.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _open_panel() -> void:
	rate_root.visible = true
	rate_root.modulate.a = 0.0
	panel.scale = Vector2(0.85, 0.85)
	hero.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(rate_root, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hero, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).set_delay(0.15)
	for i in sparks.size():
		var s := sparks[i]
		s.scale = Vector2.ZERO
		var t := create_tween()
		t.tween_interval(0.35 + i * 0.08)
		t.tween_property(s, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_panel() -> void:
	var tw := create_tween()
	tw.tween_property(rate_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void: rate_root.visible = false)


func _process(_delta: float) -> bool:
	frames += 1
	if hero and rate_root.visible:
		# Heartbeat: two quick pulses, then a rest; plus a slow bob
		var beat := fmod(frames / 30.0, 1.2)
		var pulse := 0.06 * maxf(0.0, sin(beat / 0.15 * PI)) if beat < 0.3 else 0.0
		if frames > 75:
			hero.scale = Vector2.ONE * (1.0 + pulse)
		hero.position.y = 150.0 + sin(frames * 0.1) * 8.0
		for i in sparks.size():
			sparks[i].rotation = sin(frames * 0.07 + i) * 0.15
	match frames:
		2:
			_add_menu_button()
			_build_panel()
			_build_system_card()
			_make_finger()
		20, 25, 30:
			_hide_popups()
		40:
			_snap("1_menu_heart_button")
		50:
			_tap(menu_rate)
		60:
			_open_panel()
		110:
			_snap("2_rate_card")
		140:
			_tap(btn_rate)
		200:
			_tap(btn_mail)
		250:
			_tap(btn_close)
		260:
			_close_panel()
		290:
			main.set("save_disabled", true)
			main.call("_show_screen", "play")
			main.call("_throw")
		360:
			main.set("score", 3120)
			main.set("best_score", 2400)
			main.call("_sink", "SPLASH!")
		480:
			main.call("_finish_result")
		560:
			sys_card.visible = true
			sys_card.modulate.a = 0.0
			create_tween().tween_property(sys_card, "modulate:a", 1.0, 0.25)
		600:
			_snap("3_system_card")
		650:
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
			return true
	return false
