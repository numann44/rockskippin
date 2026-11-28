extends Node2D
## Rock Skippin' - main game.
##
## Tap to throw. Then tap exactly when the stone touches the liquid:
##   PERFECT (tight window) -> high skip, combo grows
##   GOOD    (wider window) -> normal skip, combo resets
##   miss / too early / too late -> the stone sinks and the run ends.
## Skips get faster as the run goes on, so the rhythm keeps getting harder.

const Themes := preload("res://scripts/themes.gd")
const Throwables := preload("res://scripts/throwables.gd")
const Art := preload("res://scripts/art.gd")
const StoneScript := preload("res://scripts/stone.gd")
const CueScript := preload("res://scripts/cue.gd")
const BuoysScript := preload("res://scripts/buoys.gd")
const WaterShader := preload("res://shaders/water.gdshader")
const SFX := {
	"throw": preload("res://audio/throw.wav"),
	"skip": preload("res://audio/skip.wav"),
	"good": preload("res://audio/good.wav"),
	"perfect": preload("res://audio/perfect.wav"),
	"sink": preload("res://audio/sink.wav"),
	"click": preload("res://audio/click.wav"),
}

enum State { READY, FLYING, SINKING, RESULT }
enum Grade { NONE, GOOD, PERFECT, DOOMED }

const WATER_Y := 0.0
## The world is drawn 1.5x bigger than the 1080x1920 viewport: 720x1280 world units are visible.
const BASE_ZOOM := 1.5
const VIEW_W := 720.0
## Puts the water line at y=1220 on a 1920-high screen, matching the background art layout.
const CAM_Y := -173.0
const START_POS := Vector2(70, -150)
const PX_PER_METER := 50.0

## Timing windows around touchdown, in seconds.
const PERFECT_WINDOW := 0.055
const GOOD_WINDOW := 0.12
## Taps earlier than this before touchdown are ignored (no penalty).
const EARLY_GUARD := 0.3

const FIRST_HOP_TIME := 1.05
const FIRST_HOP_DIST := 560.0
const FIRST_HOP_HEIGHT := 150.0
const MIN_HOP_TIME := 0.4
const BASE_SPEED := 620.0
const MAX_SPEED := 1100.0
const HEIGHT_K := 190.0
const SAVE_PATH := "user://save.cfg"
## How long before touchdown the timing ring appears (must match cue.gd SHOW_TIME).
const CUE_SHOW_TIME := 0.55

const TEXT_DARK := Color("#2b2235")
const TEXT_PANEL := Color("#4a3328")
const GOLD := Color("#ffd166")
const MINT := Color("#b9f6ca")
const RED := Color("#ff8a80")

## Kept across scene reloads.
static var level_index := 0
static var throwable_index := 0
static var show_logo := true

var theme_cfg: Dictionary
var thr: Dictionary
var state: State = State.READY
var paused := false
var autoplay := false
var assist := false

var skips := 0
var combo := 0
var best_combo_run := 0
var perfects := 0
var best_skips := 0
var best_combo := 0

var hop_from := Vector2.ZERO
var hop_to_x := 0.0
var hop_time := 1.0
var hop_height := 100.0
var hop_t := 0.0
var hop_speed := BASE_SPEED
var in_contact := false
var contact_t := 0.0
var pending: Grade = Grade.NONE
var fail_msg := ""

var trauma := 0.0
var hitstop_left := 0.0
var slowmo_left := 0.0
var slowmo_total := 1.0
var slowmo_scale := 0.4
var zoom_punch := 0.0
var flash_alpha := 0.0
var sink_vel := Vector2.ZERO
var sink_timer := 0.0
var result_ready_at := 0.0
var ui_time := 0.0

var world: Node2D
var cam: Camera2D
var stone: Node2D
var trail: Line2D
var cue: Node2D
var buoys: Node2D
var dot_tex: Texture2D
var splash_tex: Texture2D
var ring_tex: Texture2D
var sparkle_tex: Texture2D
var puff_tex: Texture2D
var sfx_players: Array[AudioStreamPlayer] = []

var hud_root: Control
var flash_rect: ColorRect
var score_label: Label
var combo_label: Label
var dist_label: Label
var pause_btn: Control
var ready_root: Control
var logo: TextureRect
var tap_label: Label
var level_label: Label
var level_prev: Control
var level_next: Control
var picker: Control
var picker_name: Label
var result_root: Control
var result_panel: Control
var result_title: Label
var result_stats: Label
var result_best: Label
var result_stars: Array[TextureRect] = []
var btn_home: Control
var btn_retry: Control
var btn_next: Control
var pause_root: Control
var btn_resume: Control
var btn_pause_home: Control


func _ready() -> void:
	randomize()
	var themes := Themes.all()
	var things := Throwables.all()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--level="):
			level_index = int(a.get_slice("=", 1)) - 1
		elif a.begins_with("--throwable="):
			throwable_index = int(a.get_slice("=", 1)) - 1
	autoplay = "--autoplay" in args
	level_index = posmod(level_index, themes.size())
	throwable_index = posmod(throwable_index, things.size())
	theme_cfg = themes[level_index]
	thr = things[throwable_index]
	_load_save()
	assist = best_skips < 5 and not autoplay
	_load_textures()
	_build_background()
	_build_world()
	_build_hud()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	_reset()
	if autoplay:
		show_logo = false
		ready_root.visible = false
		get_tree().create_timer(0.6).timeout.connect(_throw)


# ================================================================= setup

func _load_textures() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.9))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	dot_tex = t
	splash_tex = Art.tex("fx_splash")
	ring_tex = Art.tex("fx_ripple_ring")
	sparkle_tex = Art.tex("fx_sparkle")
	puff_tex = Art.tex("fx_dust_puff")


func _tid(layer: String) -> String:
	return "bg_%s_%s" % [theme_cfg["id"], layer]


func _build_background() -> void:
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var sky_tex := Art.tex(_tid("sky"))
	if sky_tex:
		var rect := TextureRect.new()
		rect.texture = sky_tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(rect)
	else:
		var c := ColorRect.new()
		c.color = Color(theme_cfg["liquid"]).lightened(0.4)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(c)


## Adds a horizontally repeating art layer whose bottom edge sits on the water line.
func _add_layer(layer: String, scroll: float) -> void:
	var tex := Art.tex(_tid(layer))
	if tex == null:
		return
	var s := VIEW_W / float(tex.get_width())
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.scale = Vector2(s, s)
	spr.position = Vector2(0, WATER_Y + 2.0 - tex.get_height() * s)
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(scroll, 1.0)
	p.repeat_size = Vector2(VIEW_W, 0.0)
	p.repeat_times = 4
	p.add_child(spr)
	world.add_child(p)


func _build_world() -> void:
	world = Node2D.new()
	add_child(world)
	_add_layer("far", 0.2)
	_add_layer("mid", 0.45)

	buoys = BuoysScript.new()
	buoys.tex = Art.tex("obstacle_buoy")
	buoys.start_x = START_POS.x
	buoys.px_per_meter = PX_PER_METER
	world.add_child(buoys)

	var water := ColorRect.new()
	water.position = Vector2(-3000, WATER_Y - 6.0)
	water.size = Vector2(200000, 1400)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wm := ShaderMaterial.new()
	wm.shader = WaterShader
	wm.set_shader_parameter("rect_size", water.size)
	wm.set_shader_parameter("base_color", theme_cfg["liquid"])
	wm.set_shader_parameter("foam_color", theme_cfg["foam"])
	wm.set_shader_parameter("glow_color", theme_cfg["glow_color"])
	wm.set_shader_parameter("glow", theme_cfg["glow"])
	wm.set_shader_parameter("wave_amp", theme_cfg["wave"])
	var liquid_tex := Art.tex(_tid("liquid"))
	if liquid_tex:
		var s := VIEW_W / float(liquid_tex.get_width())
		wm.set_shader_parameter("liquid_tex", liquid_tex)
		wm.set_shader_parameter("use_tex", true)
		wm.set_shader_parameter("tex_world_size", Vector2(VIEW_W, liquid_tex.get_height() * s))
	water.material = wm
	world.add_child(water)

	cue = CueScript.new()
	cue.ring_tex = ring_tex
	cue.perfect_window = PERFECT_WINDOW
	cue.tint = theme_cfg["foam"]
	world.add_child(cue)

	trail = Line2D.new()
	trail.width = 12.0
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0))
	wc.add_point(Vector2(1, 1))
	trail.width_curve = wc
	var tg := Gradient.new()
	tg.set_color(0, Color(1, 1, 1, 0))
	tg.set_color(1, Color(1, 1, 1, 0.55))
	trail.gradient = tg
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	world.add_child(trail)

	stone = StoneScript.new()
	var tid: String = thr["id"]
	stone.setup(thr, Art.tex(tid), Art.tex(tid + "_spin"))
	world.add_child(stone)

	cam = Camera2D.new()
	cam.zoom = Vector2(BASE_ZOOM, BASE_ZOOM)
	world.add_child(cam)
	cam.make_current()


# ----------------------------------------------------------------- HUD helpers

func _anchor(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w


func _label(font_size: int, color: Color, outline := true) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", TEXT_DARK)
		l.add_theme_constant_override("outline_size", maxi(8, font_size / 6))
	return l


func _image(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A tappable image button (taps are hit-tested in _unhandled_input).
func _button(art_id: String, fallback_text: String, size_px: float) -> Control:
	var tex := Art.tex(art_id)
	var c: Control
	if tex:
		c = _image(tex)
	else:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#4fb3a9")
		sb.set_corner_radius_all(30)
		p.add_theme_stylebox_override("panel", sb)
		var l := _label(40, Color.WHITE)
		l.text = fallback_text
		p.add_child(l)
		c = p
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(size_px, size_px)
	c.pivot_offset = Vector2(size_px, size_px) / 2.0
	return c


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	hud_root = _full(Control.new())
	hud.add_child(hud_root)

	flash_rect = _full(ColorRect.new()) as ColorRect
	flash_rect.color = Color(1, 1, 1, 0)
	hud_root.add_child(flash_rect)

	# --- in-game HUD
	score_label = _label(170, Color.WHITE)
	_anchor(score_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 110, 300, 320))
	score_label.pivot_offset = Vector2(300, 105)
	hud_root.add_child(score_label)

	combo_label = _label(58, GOLD)
	_anchor(combo_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 315, 300, 390))
	combo_label.pivot_offset = Vector2(300, 37)
	hud_root.add_child(combo_label)

	dist_label = _label(42, Color.WHITE)
	_anchor(dist_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 385, 300, 440))
	hud_root.add_child(dist_label)

	pause_btn = _button("ui_button_pause", "II", 130)
	_anchor(pause_btn, Vector4(1, 0, 1, 0), Vector4(-175, 70, -45, 200))
	hud_root.add_child(pause_btn)

	# --- ready screen
	ready_root = _full(Control.new())
	hud_root.add_child(ready_root)

	logo = _image(Art.tex("ui_logo"))
	_anchor(logo, Vector4(0.5, 0, 0.5, 0), Vector4(-430, 120, 430, 550))
	logo.pivot_offset = Vector2(430, 215)
	ready_root.add_child(logo)

	level_prev = _button("ui_button_next", "<", 110)
	if level_prev is TextureRect:
		(level_prev as TextureRect).flip_h = true
	_anchor(level_prev, Vector4(0.5, 0, 0.5, 0), Vector4(-500, 590, -390, 700))
	ready_root.add_child(level_prev)
	level_next = _button("ui_button_next", ">", 110)
	_anchor(level_next, Vector4(0.5, 0, 0.5, 0), Vector4(390, 590, 500, 700))
	ready_root.add_child(level_next)
	level_label = _label(48, Color.WHITE)
	level_label.text = "Level %d: %s" % [level_index + 1, theme_cfg["name"]]
	_anchor(level_label, Vector4(0.5, 0, 0.5, 0), Vector4(-380, 590, 380, 700))
	ready_root.add_child(level_label)

	tap_label = _label(72, Color.WHITE)
	tap_label.text = "TAP TO THROW"
	_anchor(tap_label, Vector4(0, 0, 1, 0), Vector4(0, 760, 0, 860))
	tap_label.pivot_offset = Vector2(540, 50)
	ready_root.add_child(tap_label)
	var how := _label(38, Color.WHITE)
	how.text = "Then tap right as it touches the water!"
	_anchor(how, Vector4(0, 0, 1, 0), Vector4(40, 860, -40, 920))
	ready_root.add_child(how)

	picker = _full(Control.new())
	_anchor(picker, Vector4(0.5, 1, 0.5, 1), Vector4(-230, -470, 230, -150))
	ready_root.add_child(picker)
	var picker_img := _image(Art.tex(thr["id"]))
	_anchor(picker_img, Vector4(0, 0, 1, 0), Vector4(70, 0, -70, 230))
	picker.add_child(picker_img)
	picker_name = _label(44, Color.WHITE)
	picker_name.text = "%s" % thr["name"]
	_anchor(picker_name, Vector4(0, 0, 1, 0), Vector4(-200, 215, 200, 270))
	picker.add_child(picker_name)
	var change := _label(30, Color(1, 1, 1, 0.85))
	change.text = "tap to change"
	_anchor(change, Vector4(0, 0, 1, 0), Vector4(-200, 265, 200, 310))
	picker.add_child(change)

	# --- result screen
	result_root = _full(Control.new())
	hud_root.add_child(result_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.45)
	result_root.add_child(dim)

	var panel_tex := Art.tex("ui_panel_level_complete")
	if panel_tex:
		result_panel = _image(panel_tex)
		(result_panel as TextureRect).stretch_mode = TextureRect.STRETCH_SCALE
	else:
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#f7e4c3")
		sb.set_corner_radius_all(60)
		pc.add_theme_stylebox_override("panel", sb)
		result_panel = pc
	result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(result_panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-405, -495, 405, 495))
	result_panel.pivot_offset = Vector2(405, 495)
	result_root.add_child(result_panel)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 26)
	_anchor(box, Vector4(0, 0, 1, 1), Vector4(60, 60, -60, -150))
	result_panel.add_child(box)

	result_title = _label(92, TEXT_PANEL, false)
	box.add_child(result_title)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 10)
	star_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(star_row)
	for i in 3:
		var st := _image(Art.tex("ui_star_empty"))
		var sz := 190.0 if i == 1 else 160.0
		st.custom_minimum_size = Vector2(sz, sz)
		st.pivot_offset = Vector2(sz, sz) / 2.0
		star_row.add_child(st)
		result_stars.append(st)
	result_stats = _label(54, TEXT_PANEL, false)
	box.add_child(result_stats)
	result_best = _label(38, Color(TEXT_PANEL, 0.75), false)
	box.add_child(result_best)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	btn_home = _button("ui_button_home", "HOME", 170)
	btn_retry = _button("ui_button_retry", "RETRY", 200)
	btn_next = _button("ui_button_next", "NEXT", 170)
	row.add_child(btn_home)
	row.add_child(btn_retry)
	row.add_child(btn_next)

	# --- pause screen
	pause_root = _full(Control.new())
	hud_root.add_child(pause_root)
	var pdim := _full(ColorRect.new()) as ColorRect
	pdim.color = Color(0.1, 0.07, 0.15, 0.55)
	pause_root.add_child(pdim)
	var ptitle := _label(110, Color.WHITE)
	ptitle.text = "PAUSED"
	_anchor(ptitle, Vector4(0, 0.5, 1, 0.5), Vector4(0, -360, 0, -200))
	pause_root.add_child(ptitle)
	btn_resume = _button("ui_button_play", "PLAY", 230)
	_anchor(btn_resume, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-260, -115, -30, 115))
	pause_root.add_child(btn_resume)
	btn_pause_home = _button("ui_button_home", "HOME", 230)
	_anchor(btn_pause_home, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(30, -115, 260, 115))
	pause_root.add_child(btn_pause_home)
	pause_root.visible = false


# ================================================================= save data

func _load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		best_skips = int(cf.get_value("best", theme_cfg["id"], 0))
		best_combo = int(cf.get_value("combo", theme_cfg["id"], 0))


func _save() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("best", theme_cfg["id"], best_skips)
	cf.set_value("combo", theme_cfg["id"], best_combo)
	cf.save(SAVE_PATH)


# ================================================================= input

func _hit(c: Control, pos: Vector2) -> bool:
	return c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.index != 0 or not t.pressed:
		return
	var pos := t.position
	if paused:
		if _hit(btn_resume, pos):
			_press(btn_resume)
			_set_paused(false)
		elif _hit(btn_pause_home, pos):
			_go_home()
		return
	match state:
		State.READY:
			if _hit(level_prev, pos):
				_press(level_prev)
				_change_level(-1)
			elif _hit(level_next, pos):
				_press(level_next)
				_change_level(1)
			elif _hit(picker, pos):
				_play("click")
				throwable_index = posmod(throwable_index + 1, Throwables.all().size())
				get_tree().reload_current_scene()
			else:
				_throw()
		State.FLYING:
			if _hit(pause_btn, pos):
				_press(pause_btn)
				_set_paused(true)
			else:
				_on_tap()
		State.RESULT:
			if _now() < result_ready_at:
				return
			if _hit(btn_home, pos):
				_go_home()
			elif _hit(btn_next, pos):
				_press(btn_next)
				_change_level(1)
			else:
				_press(btn_retry)
				_reset()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _press(c: Control) -> void:
	_play("click")
	c.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _change_level(step: int) -> void:
	level_index = posmod(level_index + step, Themes.all().size())
	show_logo = false
	get_tree().reload_current_scene()


func _go_home() -> void:
	_play("click")
	show_logo = true
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _set_paused(on: bool) -> void:
	paused = on
	pause_root.visible = on
	world.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


# ================================================================= the skip mechanic

func _throw() -> void:
	if state != State.READY:
		return
	state = State.FLYING
	show_logo = false
	ready_root.visible = false
	pause_btn.visible = true
	score_label.visible = true
	hop_from = stone.position
	hop_speed = BASE_SPEED * float(thr["speed"])
	hop_time = FIRST_HOP_TIME
	hop_height = FIRST_HOP_HEIGHT
	hop_to_x = hop_from.x + FIRST_HOP_DIST * float(thr["speed"])
	hop_t = 0.0
	in_contact = false
	pending = Grade.NONE
	stone.spin_speed = 26.0
	_play("throw")
	_puff(stone.position)
	_shake(0.12)
	Input.vibrate_handheld(15)


func _hop_pos(u: float) -> Vector2:
	var x := lerpf(hop_from.x, hop_to_x, u)
	var y := lerpf(hop_from.y, WATER_Y, u) - 4.0 * hop_height * u * (1.0 - u)
	return Vector2(x, y)


## Seconds until touchdown (negative = touchdown already happened this many seconds ago).
func _time_to_touchdown() -> float:
	if in_contact:
		return -contact_t
	return hop_time - hop_t


func _on_tap() -> void:
	if state != State.FLYING or pending != Grade.NONE:
		return
	var err := -_time_to_touchdown()  # < 0 early, > 0 late
	if err < -EARLY_GUARD:
		return  # far from the water: ignore stray taps
	var grade := Grade.NONE
	if absf(err) <= PERFECT_WINDOW:
		grade = Grade.PERFECT
	elif absf(err) <= GOOD_WINDOW:
		grade = Grade.GOOD
	if grade == Grade.NONE:
		# Tapped too early: the stone is doomed and sinks when it lands
		pending = Grade.DOOMED
		fail_msg = "TOO EARLY!"
		_feedback("TOO EARLY!", RED, 64)
		Input.vibrate_handheld(30)
		return
	if in_contact:
		in_contact = false
		_skip(grade, contact_t)
	else:
		pending = grade


func _update_flight(delta: float) -> void:
	if in_contact:
		contact_t += delta
		stone.position.x += hop_speed * 0.2 * delta
		stone.position.y = minf(contact_t * 150.0, 16.0)
		if contact_t > GOOD_WINDOW:
			_sink("TOO LATE!")
	else:
		hop_t += delta
		var u := hop_t / hop_time
		if u >= 1.0:
			var leftover := hop_t - hop_time
			stone.position = Vector2(hop_to_x, WATER_Y)
			match pending:
				Grade.PERFECT, Grade.GOOD:
					_skip(pending, leftover)
				Grade.DOOMED:
					_sink(fail_msg)
				_:
					in_contact = true
					contact_t = leftover
					_ripple(stone.position, 0.5)
		else:
			var p := _hop_pos(u)
			var dir := p - stone.position
			stone.position = p
			if dir.length() > 0.01:
				stone.rotation = lerp_angle(stone.rotation, dir.angle() * 0.5, minf(1.0, 14.0 * delta))
	trail.add_point(stone.position)
	while trail.get_point_count() > 20:
		trail.remove_point(0)


func _skip(grade: Grade, leftover: float) -> void:
	skips += 1
	var perfect := grade == Grade.PERFECT
	if perfect:
		combo += 1
		perfects += 1
		best_combo_run = maxi(best_combo_run, combo)
	else:
		combo = 0
	var at := Vector2(stone.position.x, WATER_Y)

	# Next hop: shorter every skip (faster rhythm), a bit higher and longer on PERFECT
	var keep := float(thr["keep"])
	var shrink := 1.0 - float(theme_cfg["speed_up"]) / keep
	hop_time = maxf(MIN_HOP_TIME, float(theme_cfg["hop_time"]) * pow(shrink, skips - 1))
	hop_speed = minf(MAX_SPEED, BASE_SPEED * float(thr["speed"]) * (1.0 + 0.012 * skips))
	if not perfect:
		hop_speed *= 0.9
	hop_height = HEIGHT_K * hop_time * hop_time * float(theme_cfg["height"]) * float(thr["bounce"])
	if perfect:
		hop_height *= 1.3
	hop_from = at
	hop_to_x = at.x + hop_speed * hop_time
	hop_t = clampf(leftover, 0.0, 0.05)
	pending = Grade.NONE
	in_contact = false
	stone.position = at

	# Juice
	var strength := 1.0 if perfect else 0.6
	_splash(at, strength)
	_ripple(at, strength)
	_squash()
	_pop(score_label, 1.35)
	if perfect:
		_sparkles(at)
		_hitstop(0.05)
		zoom_punch = 0.05
		flash_alpha = 0.18
		_shake(0.28)
		_play("perfect", 1.0 + minf(combo - 1, 12) * 0.045)
		_play("skip", 1.1)
		Input.vibrate_handheld(35)
		_feedback("PERFECT!" if combo < 2 else "PERFECT x%d" % combo, GOLD, 84)
		if combo >= 2:
			_pop(combo_label, 1.4)
		if combo > 0 and combo % 5 == 0:
			_start_slowmo(0.7, 0.35)
			_feedback("%d IN A ROW!" % combo, Color.WHITE, 60, 110.0)
	else:
		_shake(0.15)
		_play("good")
		_play("skip", 0.95)
		Input.vibrate_handheld(18)
		_feedback("GOOD", MINT, 64)


func _sink(msg: String) -> void:
	state = State.SINKING
	in_contact = false
	pending = Grade.NONE
	sink_timer = 1.4
	sink_vel = Vector2(hop_speed * 0.2, 70.0)
	stone.position.y = maxf(stone.position.y, WATER_Y)
	stone.z_index = -1
	stone.spin_speed = 2.0
	var at := Vector2(stone.position.x, WATER_Y)
	_splash(at, 1.4)
	_ripple(at, 1.3)
	_bubbles(at)
	_shake(0.55)
	_start_slowmo(0.6, 0.35)
	_play("sink")
	Input.vibrate_handheld(80)
	if msg != "" and msg != "TOO EARLY!":
		_feedback(msg, RED, 72)
	combo = 0


func _update_sink(delta: float) -> void:
	sink_vel.x = move_toward(sink_vel.x, 0.0, 150.0 * delta)
	stone.position += sink_vel * delta
	stone.rotation += delta * 0.8
	stone.modulate.a = maxf(0.0, stone.modulate.a - delta * 0.7)
	if trail.get_point_count() > 0:
		trail.remove_point(0)
	sink_timer -= delta
	if sink_timer <= 0.0:
		_show_result()


# ================================================================= loop

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	ui_time += real_dt
	_update_time_scale(real_dt)
	if paused:
		return
	if autoplay and state == State.FLYING and pending == Grade.NONE:
		# Taps on the frame closest to touchdown (also works right after touchdown)
		if _time_to_touchdown() <= delta * 0.5:
			_on_tap()
	match state:
		State.FLYING:
			_update_flight(delta)
		State.SINKING:
			_update_sink(delta)
	_update_cue()
	_update_camera(real_dt)
	_update_hud(real_dt)


func _update_cue() -> void:
	var flying := state == State.FLYING
	cue.show_shadow = flying and not in_contact
	cue.shadow_x = stone.position.x
	cue.shadow_height = -stone.position.y
	var t := _time_to_touchdown()
	cue.active = flying and not in_contact and pending != Grade.DOOMED and t <= CUE_SHOW_TIME
	cue.time_left = t
	cue.target = Vector2(hop_to_x, WATER_Y)
	cue.queue_redraw()
	buoys.view_center_x = cam.position.x


func _update_camera(real_dt: float) -> void:
	var target_x := START_POS.x + VIEW_W * 0.25
	if state != State.READY:
		target_x = maxf(target_x, stone.position.x + VIEW_W * 0.15)
	cam.position.x = lerpf(cam.position.x, target_x, minf(1.0, 10.0 * real_dt))
	cam.position.y = CAM_Y
	zoom_punch = move_toward(zoom_punch, 0.0, real_dt * 0.25)
	var z := BASE_ZOOM * (1.0 + zoom_punch)
	cam.zoom = Vector2(z, z)
	trauma = maxf(trauma - real_dt * 1.8, 0.0)
	var s := trauma * trauma
	cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 20.0 * s


func _update_hud(real_dt: float) -> void:
	var meters := int(maxf(0.0, stone.position.x - START_POS.x) / PX_PER_METER)
	score_label.text = str(skips)
	dist_label.text = "%d m" % meters
	combo_label.text = "COMBO x%d" % combo if combo >= 2 else ""
	dist_label.visible = score_label.visible
	if ready_root.visible:
		tap_label.scale = Vector2.ONE * (1.0 + 0.06 * sin(ui_time * 4.0))
		var b := 0.0 if not show_logo else sin(ui_time * 2.0) * 8.0
		logo.position.y = 120.0 + b
		stone.position = START_POS + Vector2(0, sin(ui_time * 2.5) * 6.0)
	if flash_alpha > 0.0:
		flash_alpha = maxf(0.0, flash_alpha - real_dt * 1.5)
	flash_rect.color.a = flash_alpha


# ================================================================= effects

func _shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


func _start_slowmo(duration: float, scale: float) -> void:
	slowmo_total = duration
	slowmo_left = duration
	slowmo_scale = scale


func _hitstop(duration: float) -> void:
	hitstop_left = maxf(hitstop_left, duration)


func _update_time_scale(real_dt: float) -> void:
	var ts := 1.0
	if slowmo_left > 0.0:
		slowmo_left -= real_dt
		var k := 1.0 - slowmo_left / slowmo_total
		ts = lerpf(slowmo_scale, 1.0, clampf((k - 0.3) / 0.7, 0.0, 1.0))
	# Learning assist: for new players the first few landings slow down a little
	if assist and state == State.FLYING and skips < 3 and pending == Grade.NONE:
		var t := _time_to_touchdown()
		if t > -GOOD_WINDOW and t < 0.35:
			ts = minf(ts, 0.55)
	if hitstop_left > 0.0:
		hitstop_left -= real_dt
		ts = 0.05
	if paused:
		ts = 1.0
	Engine.time_scale = ts


func _play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	for p in sfx_players:
		if not p.playing:
			p.stream = SFX[sound]
			p.pitch_scale = pitch
			p.volume_db = volume_db
			p.play()
			return


func _particles(pos: Vector2, tex: Texture2D) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = tex
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.z_index = 5
	return p


func _emit(p: CPUParticles2D) -> void:
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.6).timeout.connect(p.queue_free)


func _ramp(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(c, 1.0))
	g.set_color(1, Color(c.lightened(0.3), 0.0))
	return g


func _splash(at: Vector2, strength: float) -> void:
	var splash_col: Color = theme_cfg["splash"]
	if splash_tex:
		var spr := Sprite2D.new()
		spr.texture = splash_tex
		spr.hframes = 8
		var sc := 0.42 * strength + 0.18
		spr.scale = Vector2(sc, sc)
		spr.position = at + Vector2(0, -splash_tex.get_height() * sc * 0.42)
		spr.modulate = splash_col.lightened(0.25)
		spr.z_index = 4
		world.add_child(spr)
		var tw := create_tween()
		tw.tween_property(spr, "frame", 7, 0.38)
		tw.tween_callback(spr.queue_free)
	var drops := _particles(at, dot_tex)
	drops.amount = int(10 + 16 * strength)
	drops.lifetime = 0.7
	drops.direction = Vector2(0.25, -1.0)
	drops.spread = 40.0
	drops.initial_velocity_min = 160.0 * strength + 60.0
	drops.initial_velocity_max = 380.0 * strength + 120.0
	drops.gravity = Vector2(0, 1300)
	drops.scale_amount_min = 0.2
	drops.scale_amount_max = 0.5
	drops.color_ramp = _ramp(splash_col.lightened(0.35))
	_emit(drops)


func _ripple(at: Vector2, strength: float) -> void:
	if ring_tex == null:
		return
	for i in 2:
		var spr := Sprite2D.new()
		spr.texture = ring_tex
		spr.position = at + Vector2(0, 3)
		spr.scale = Vector2(0.06, 0.06)
		spr.modulate = Color(theme_cfg["foam"], 0.9)
		spr.z_index = 1
		world.add_child(spr)
		var tw := create_tween()
		var end := (0.3 + 0.2 * strength) * (1.0 - 0.35 * i)
		tw.tween_interval(0.08 * i)
		tw.tween_property(spr, "scale", Vector2(end, end), 0.8).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
		tw.tween_callback(spr.queue_free)


func _sparkles(at: Vector2) -> void:
	var p := _particles(at + Vector2(0, -20), sparkle_tex if sparkle_tex else dot_tex)
	p.amount = 10
	p.lifetime = 0.6
	p.direction = Vector2(0, -1)
	p.spread = 80.0
	p.initial_velocity_min = 160.0
	p.initial_velocity_max = 340.0
	p.gravity = Vector2(0, 500)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.28
	p.color_ramp = _ramp(GOLD)
	_emit(p)


func _bubbles(at: Vector2) -> void:
	var p := _particles(at + Vector2(0, 30), dot_tex)
	p.amount = 18
	p.lifetime = 1.2
	p.explosiveness = 0.4
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.gravity = Vector2(0, -120)
	p.scale_amount_min = 0.15
	p.scale_amount_max = 0.35
	p.color_ramp = _ramp(Color(theme_cfg["foam"]))
	p.z_index = 0
	_emit(p)


func _puff(at: Vector2) -> void:
	if puff_tex == null:
		return
	var spr := Sprite2D.new()
	spr.texture = puff_tex
	spr.position = at + Vector2(-30, 0)
	spr.scale = Vector2(0.15, 0.15)
	spr.flip_h = true
	world.add_child(spr)
	var tw := create_tween()
	tw.tween_property(spr, "scale", Vector2(0.4, 0.4), 0.4).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.4)
	tw.tween_callback(spr.queue_free)


func _squash() -> void:
	stone.scale = Vector2(1.35, 0.62)
	var tw := create_tween()
	tw.tween_property(stone, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _pop(c: Control, amount: float) -> void:
	c.scale = Vector2(amount, amount)
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Big feedback text that pops above the landing spot (screen space, never cut off).
func _feedback(text: String, color: Color, font_size: int, extra_up := 0.0) -> void:
	var l := _label(font_size, color)
	l.text = text
	var w := 900.0
	var h := 140.0
	var screen := get_viewport().get_visible_rect().size
	var sp := get_viewport().get_canvas_transform() * stone.position
	l.size = Vector2(w, h)
	l.position = Vector2(clampf(sp.x - w / 2.0, 20.0, screen.x - w - 20.0), clampf(sp.y - 300.0 - extra_up, 480.0, screen.y - 300.0))
	l.pivot_offset = Vector2(w / 2.0, h / 2.0)
	l.scale = Vector2(0.4, 0.4)
	hud_root.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 90.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.2)
	tw.tween_callback(l.queue_free)


# ================================================================= result / reset

func _show_result() -> void:
	state = State.RESULT
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	hitstop_left = 0.0
	pause_btn.visible = false
	result_ready_at = _now() + 0.6
	var meters := int(maxf(0.0, stone.position.x - START_POS.x) / PX_PER_METER)
	var stars := 0
	for g in theme_cfg["goals"]:
		if skips >= int(g):
			stars += 1
	var new_best := skips > best_skips
	if new_best:
		best_skips = skips
	best_combo = maxi(best_combo, best_combo_run)
	_save()
	var titles := ["Splash!", "Nice!", "Great!", "Legendary!"]
	result_title.text = "NEW BEST!" if new_best and skips > 0 else String(titles[stars])
	result_stats.text = "%d skips   %d m" % [skips, meters]
	result_best.text = "Best: %d skips   Best combo: x%d" % [best_skips, best_combo]
	var full := Art.tex("ui_star_full")
	var empty := Art.tex("ui_star_empty")
	for i in 3:
		var st := result_stars[i]
		st.texture = empty
		st.scale = Vector2.ONE
		if i < stars:
			var tw := create_tween()
			tw.tween_interval(0.35 + 0.25 * i)
			tw.tween_callback(func():
				st.texture = full
				st.scale = Vector2(1.5, 1.5)
				_play("good", 1.0 + 0.15 * i))
			tw.tween_property(st, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	result_root.visible = true
	result_panel.scale = Vector2(0.6, 0.6)
	result_root.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.tween_property(result_panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(result_root, "modulate:a", 1.0, 0.2)


func _reset() -> void:
	state = State.READY
	paused = false
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	hitstop_left = 0.0
	skips = 0
	combo = 0
	best_combo_run = 0
	perfects = 0
	in_contact = false
	pending = Grade.NONE
	stone.position = START_POS
	stone.rotation = 0.0
	stone.scale = Vector2.ONE
	stone.modulate.a = 1.0
	stone.z_index = 0
	stone.spin_speed = 4.0
	trail.clear_points()
	cam.position = Vector2(START_POS.x + VIEW_W * 0.25, CAM_Y)
	result_root.visible = false
	pause_root.visible = false
	pause_btn.visible = false
	ready_root.visible = true
	logo.visible = show_logo
	score_label.visible = not show_logo
	world.process_mode = Node.PROCESS_MODE_INHERIT
