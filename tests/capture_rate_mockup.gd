extends SceneTree
## Video of the RATE US flow in the real game (art pack 37 v3):
## the menu with the RATE button, real taps opening the card (Heart stone, one line, RATE,
## envelope, close X), then the automatic moment: a NEW BEST game over card for an eligible player,
## where the game asks the store for its rating card (drawn here as a plain stand-in; the stores
## draw it). Real touches go through the game's input. Needs a window; never writes the real save.
## Needs a window; never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --fixed-fps 30 --write-movie /tmp/rate/rate.avi --script res://tests/capture_rate_mockup.gd -- --out=/tmp/rate

const Art := preload("res://scripts/art.gd")
const MissionsScript := preload("res://scripts/missions.gd")
const TEXT_DARK := Color("#2b2235")

var out_dir := "user://shots"
var main: Node
var frames := 0
var settled_at := 0
var shown_at := 0
var layer: CanvasLayer
var finger: Control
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
	cf.set_value("rate", "runs", 40)
	cf.set_value("rate", "days", 6)
	cf.set_value("rate", "last_day", MissionsScript.today())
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


## Plain stand-in for the stores' own rating card (Apple / Google draw it; it cannot be styled)
func _build_system_card() -> void:
	sys_card = Control.new()
	sys_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	sys_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(sys_card)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finger.pivot_offset = Vector2(55, 55)
	finger.draw.connect(func() -> void:
		finger.draw_circle(Vector2(55, 55), 50, Color(1, 1, 1, 0.45))
		finger.draw_arc(Vector2(55, 55), 50, 0, TAU, 40, Color(1, 1, 1, 0.9), 5.0))
	finger.visible = false
	layer.add_child(finger)


func _touch(pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)


func _tap(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	_touch(p, true)
	get_root().get_tree().create_timer(0.1).timeout.connect(func() -> void: _touch(p, false))
	finger.global_position = p - Vector2(55, 55)
	finger.visible = true
	finger.scale = Vector2(1.2, 1.2)
	var tw := create_tween()
	tw.tween_property(finger, "scale", Vector2(0.8, 0.8), 0.12)
	tw.tween_property(finger, "scale", Vector2.ONE, 0.12)
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void: finger.visible = false)


func _card() -> Control:
	return main.get("rate_root")


func _process(_delta: float) -> bool:
	frames += 1
	var card := _card()
	match frames:
		2:
			_build_system_card()
			_make_finger()
		20, 25, 30:
			_hide_popups()
		40:
			_snap("1_menu_rate_button")
		50:
			_tap(main.get("btn_rate"))
		110:
			_snap("2_rate_card")
			print("card open: ", card.visible)
		140:
			_tap(card.get("btn_rate"))
		200:
			_tap(card.get("btn_mail"))
		250:
			_tap(card.get("btn_close"))
		275:
			print("card closed: ", not card.visible, " rated: ", main.get("rate").rated)
			# Back to an eligible player for the automatic moment
			main.get("rate").rated = false
		290:
			main.set("save_disabled", true)
			main.call("_show_screen", "play")
			main.call("_throw")
		296:
			# A good run near its end: no forced misses; the stone simply ends the run by itself
			main.set("best_score", 2400)
			main.set("score", 3120)
			main.set("revived", true)
	if frames > 296 and settled_at == 0 and main.get("state") == 3 and main.get("result_settled"):
		settled_at = frames
		print("x2 visible: ", (main.get("x2_btn") as Control).visible, " pending: ", main.get("rate").pending)
	if settled_at > 0 and frames == settled_at + 75 and main.get("rate").pending and (main.get("x2_btn") as Control).visible:
		# x2 still on the card: the ask waits for the calm menu
		_tap(main.get("btn_home"))
	if settled_at > 0 and not sys_card.visible and main.get("rate").last_prompt > 0.0:
		print("store card asked at frame ", frames)
		shown_at = frames
		sys_card.visible = true
		sys_card.modulate.a = 0.0
		create_tween().tween_property(sys_card, "modulate:a", 1.0, 0.25)
	if shown_at > 0 and frames == shown_at + 40:
		_snap("3_system_card")
	if (shown_at > 0 and frames >= shown_at + 70) or frames > 2400:
		for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
		return true
	return false
