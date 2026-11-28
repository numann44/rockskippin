extends Node2D
## Rock Skippin - main game loop.
## Gameplay: touch the screen, pull back like a slingshot, release.
## The flatter and faster the stone hits the liquid, the more it skips.

const Themes := preload("res://scripts/themes.gd")
const Throwables := preload("res://scripts/throwables.gd")
const Art := preload("res://scripts/art.gd")
const HillsScript := preload("res://scripts/hills.gd")
const CloudsScript := preload("res://scripts/clouds.gd")
const ShoreScript := preload("res://scripts/shore.gd")
const MarkersScript := preload("res://scripts/markers.gd")
const RipplesScript := preload("res://scripts/ripples.gd")
const StoneScript := preload("res://scripts/stone.gd")
const AimScript := preload("res://scripts/aim.gd")
const CueScript := preload("res://scripts/cue.gd")
const StarsScript := preload("res://scripts/stars.gd")
const SkyShader := preload("res://shaders/sky.gdshader")
const WaterShader := preload("res://shaders/water.gdshader")

enum State { AIM, FLYING, SINKING, RESULT }

const GRAVITY := 1150.0
const WATER_Y := 0.0
const START_POS := Vector2(40, -135)
## Throw speed comes from how fast the player flicks (screen px/s).
const FLICK_MIN := 500.0
const FLICK_MAX := 4200.0
const MIN_SPEED := 650.0
const MAX_SPEED := 1750.0
const FLICK_SAMPLE_TIME := 0.09
const SKIP_MAX_ANGLE := 30.0
const PERFECT_SAVE_ANGLE := 42.0
const MIN_SKIP_VX := 190.0
## Tap timing windows around the moment the stone touches the liquid (seconds).
const PERFECT_WINDOW := 0.075
const GOOD_WINDOW := 0.17
const EARLY_LIMIT := 0.3
const LATE_WINDOW := 0.07
const CUE_LEAD := 0.6
const PX_PER_METER := 50.0
## World is shown 1.5x bigger than the 1080x1920 viewport, so 720x1280 world units are visible.
const BASE_ZOOM := 1.5
const LAYER_W := 720.0
const CAM_HOME := Vector2(220, -230)
const SAVE_PATH := "user://save.cfg"

## Kept across scene reloads (level change / throwable change).
static var level_index := 0
static var throwable_index := 0

var theme_cfg: Dictionary
var thr: Dictionary
var gravity := GRAVITY
var state: State = State.AIM
var vel := Vector2.ZERO
var skips := 0
var combo := 0
var best_skips := 0
var unlocked := 1
var max_x := 0.0
var dragging := false
var drag_start := Vector2.ZERO
var drag_samples: Array = []
var game_time := 0.0
var tap_time := -100.0
var last_contact_time := -100.0
var late_tap_open := false
var pre_contact_vel := Vector2.ZERO
var trauma := 0.0
var slowmo_left := 0.0
var slowmo_total := 1.0
var slowmo_scale := 0.3
var hitstop_left := 0.0
var sink_timer := 0.0
var result_ready_at := 0.0
var first_throw_done := false
var first_contact := true
var flash_alpha := 0.0
var hint_time := 0.0
var last_stars := 0
var autoplay := false

var world: Node2D
var cam: Camera2D
var stone: Node2D
var trail: Line2D
var ripples: Node2D
var aim: Node2D
var cue: Node2D
var sky_mat: ShaderMaterial
var dot_tex: Texture2D
var splash_ramp: Gradient

var skip_label: Label
var skip_tween: Tween
var combo_label: Label
var dist_label: Label
var best_label: Label
var hint_label: Label
var flash_rect: ColorRect
var hud_root: Control
var throwable_button: PanelContainer
var throwable_label: Label
var result_panel: PanelContainer
var result_title: Label
var result_body: Label
var result_stars: Control
var retry_button: PanelContainer
var next_button: PanelContainer


func _ready() -> void:
	randomize()
	var themes := Themes.all()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			level_index = int(a.get_slice("=", 1)) - 1
		elif a.begins_with("--throwable="):
			throwable_index = int(a.get_slice("=", 1)) - 1
	var things := Throwables.all()
	level_index = clampi(level_index, 0, themes.size() - 1)
	throwable_index = clampi(throwable_index, 0, things.size() - 1)
	theme_cfg = themes[level_index]
	thr = things[throwable_index]
	gravity = GRAVITY * float(theme_cfg["gravity"])
	_load_save()
	_make_textures()
	_build_background()
	_build_world()
	_build_hud()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	_reset_throw()
	# Test helpers: `godot -- --autothrow` throws automatically,
	# `--autoplay` also taps at the right moment on every skip.
	var args := OS.get_cmdline_user_args()
	autoplay = "--autoplay" in args
	if autoplay or "--autothrow" in args:
		get_tree().create_timer(0.6).timeout.connect(_auto_throw)


func _auto_throw() -> void:
	drag_start = Vector2(300, 1300)
	drag_samples = [[drag_start, _now() - 0.08], [drag_start + Vector2(260, -40), _now()]]
	_try_throw()


# ---------------------------------------------------------------- setup

func _make_textures() -> void:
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

	var splash: Color = theme_cfg["splash"]
	splash_ramp = Gradient.new()
	splash_ramp.set_color(0, Color(splash, 0.95))
	splash_ramp.set_color(1, Color(splash.lightened(0.3), 0.0))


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
		return
	var sky := ColorRect.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SkyShader
	sky_mat.set_shader_parameter("top_color", theme_cfg["sky_top"])
	sky_mat.set_shader_parameter("horizon_color", theme_cfg["sky_horizon"])
	sky_mat.set_shader_parameter("sun_color", theme_cfg["sun"])
	sky_mat.set_shader_parameter("star_density", theme_cfg["stars"])
	sky.material = sky_mat
	bg.add_child(sky)


func _add_parallax(node: Node2D, scroll: float, width: float, autoscroll := Vector2.ZERO) -> void:
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(scroll, 1.0)
	p.repeat_size = Vector2(width, 0.0)
	p.repeat_times = 5
	p.autoscroll = autoscroll
	p.add_child(node)
	world.add_child(p)


## Adds an art layer (bottom edge sits on the water line). Returns false if the art is missing.
func _add_art_layer(layer: String, scroll: float, bottom_y: float) -> bool:
	var tex := Art.tex(_tid(layer))
	if tex == null:
		return false
	var s := LAYER_W / float(tex.get_width())
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.scale = Vector2(s, s)
	spr.position = Vector2(0, bottom_y - tex.get_height() * s)
	var holder := Node2D.new()
	holder.add_child(spr)
	_add_parallax(holder, scroll, LAYER_W)
	return true


func _build_world() -> void:
	world = Node2D.new()
	add_child(world)

	if Art.tex(_tid("sky")) == null:
		var clouds := CloudsScript.new()
		clouds.color = theme_cfg["clouds"]
		clouds.width = 3000.0
		_add_parallax(clouds, 0.06, 3000.0, Vector2(-10, 0))

	if not _add_art_layer("far", 0.15, 30.0):
		var far := HillsScript.new()
		far.color = theme_cfg["far"]
		far.width = 2600.0
		far.base_height = 280.0
		far.amp = 90.0
		far.seed_val = 1.3
		_add_parallax(far, 0.15, 2600.0)

	if not _add_art_layer("mid", 0.4, 30.0):
		var mid := HillsScript.new()
		mid.color = theme_cfg["mid"]
		mid.tree_color = theme_cfg["trees"]
		mid.width = 2200.0
		mid.base_height = 110.0
		mid.amp = 45.0
		mid.seed_val = 4.1
		mid.trees = true
		mid.tree_scale = 1.5
		_add_parallax(mid, 0.4, 2200.0)

	var markers := MarkersScript.new()
	markers.start_x = START_POS.x
	markers.px_per_meter = PX_PER_METER
	world.add_child(markers)

	var water := ColorRect.new()
	water.position = Vector2(-3000, WATER_Y - 6.0)
	water.size = Vector2(120000, 1400)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wm := ShaderMaterial.new()
	wm.shader = WaterShader
	wm.set_shader_parameter("rect_size", water.size)
	wm.set_shader_parameter("shallow_color", theme_cfg["liquid_shallow"])
	wm.set_shader_parameter("deep_color", theme_cfg["liquid_deep"])
	wm.set_shader_parameter("foam_color", theme_cfg["foam"])
	wm.set_shader_parameter("glow_color", theme_cfg["glow_color"])
	wm.set_shader_parameter("glow", theme_cfg["glow"])
	wm.set_shader_parameter("wave_amp", theme_cfg["wave"])
	var liquid_tex := Art.tex(_tid("liquid"))
	if liquid_tex:
		wm.set_shader_parameter("liquid_tex", liquid_tex)
		wm.set_shader_parameter("use_tex", true)
		var s := LAYER_W / float(liquid_tex.get_width())
		wm.set_shader_parameter("tex_world_size", Vector2(LAYER_W, liquid_tex.get_height() * s))
	water.material = wm
	world.add_child(water)

	var shore := ShoreScript.new()
	shore.rock_color = theme_cfg["shore"]
	shore.grass_color = theme_cfg["shore_top"]
	world.add_child(shore)

	ripples = RipplesScript.new()
	ripples.color = theme_cfg["foam"]
	world.add_child(ripples)

	trail = Line2D.new()
	trail.width = 9.0
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0))
	wc.add_point(Vector2(1, 1))
	trail.width_curve = wc
	var tg := Gradient.new()
	tg.set_color(0, Color(1, 1, 1, 0))
	tg.set_color(1, Color(1, 1, 1, 0.6))
	trail.gradient = tg
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	world.add_child(trail)

	stone = StoneScript.new()
	stone.setup(thr, Art.tex(thr["id"]), Art.tex(thr["id"] + "_spin"))
	world.add_child(stone)

	aim = AimScript.new()
	world.add_child(aim)

	cue = CueScript.new()
	cue.window = PERFECT_WINDOW
	cue.lead = CUE_LEAD
	world.add_child(cue)

	cam = Camera2D.new()
	cam.position = CAM_HOME
	cam.zoom = Vector2(BASE_ZOOM, BASE_ZOOM)
	world.add_child(cam)
	cam.make_current()


func _anchor(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w


func _make_label(font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.12, 0.2, 0.75))
	l.add_theme_constant_override("outline_size", maxi(6, font_size / 7))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
	l.add_theme_constant_override("shadow_offset_y", 4)
	return l


## A tappable button. Taps are hit-tested in _unhandled_input, so it ignores the mouse itself.
func _make_button(text: String, font_size: int, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(28)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.border_color = color.darkened(0.45)
	sb.border_width_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	var l := _make_label(font_size, Color.WHITE)
	l.text = text
	p.add_child(l)
	return p


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	hud_root = root

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	var name_label := _make_label(40, Color.WHITE)
	name_label.text = "Level %d  -  %s" % [level_index + 1, theme_cfg["name"]]
	_anchor(name_label, Vector4(0, 0, 1, 0), Vector4(40, 70, -40, 130))
	root.add_child(name_label)

	skip_label = _make_label(160, Color.WHITE)
	_anchor(skip_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 140, 300, 340))
	skip_label.pivot_offset = Vector2(300, 100)
	root.add_child(skip_label)

	combo_label = _make_label(48, Color("#ffd166"))
	_anchor(combo_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 460, 300, 530))
	root.add_child(combo_label)

	dist_label = _make_label(50, Color.WHITE)
	_anchor(dist_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 340, 300, 410))
	root.add_child(dist_label)

	best_label = _make_label(34, Color(1, 1, 1, 0.85))
	_anchor(best_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 410, 300, 460))
	root.add_child(best_label)

	hint_label = _make_label(52, Color.WHITE)
	hint_label.text = "Flick forward to throw.\nTap when the stone hits the water!"
	_anchor(hint_label, Vector4(0, 1, 1, 1), Vector4(40, -470, -40, -300))
	root.add_child(hint_label)

	throwable_button = _make_button("", 38, Color(0.1, 0.2, 0.3, 0.75))
	throwable_label = throwable_button.get_child(0) as Label
	throwable_label.text = "%s   (tap to change)" % thr["name"]
	_anchor(throwable_button, Vector4(0.5, 1, 0.5, 1), Vector4(-380, -230, 380, -120))
	root.add_child(throwable_button)

	result_panel = PanelContainer.new()
	result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(result_panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-430, -440, 430, 440))
	result_panel.pivot_offset = Vector2(430, 440)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.13, 0.22, 0.86)
	sb.set_corner_radius_all(48)
	sb.set_content_margin_all(44)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(4)
	result_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(result_panel)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	result_panel.add_child(box)

	result_title = _make_label(84, Color("#ffd166"))
	box.add_child(result_title)
	result_stars = StarsScript.new()
	result_stars.custom_minimum_size = Vector2(600, 190)
	result_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(result_stars)
	result_body = _make_label(50, Color.WHITE)
	box.add_child(result_body)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	box.add_child(row)
	retry_button = _make_button("RETRY", 46, Color("#3a86ff"))
	row.add_child(retry_button)
	next_button = _make_button("NEXT LEVEL", 46, Color("#06d6a0"))
	row.add_child(next_button)

	var again := _make_label(32, Color(1, 1, 1, 0.7))
	again.text = "Tap anywhere to retry"
	box.add_child(again)
	result_panel.visible = false


func _on_resize() -> void:
	if sky_mat:
		var s := get_viewport().get_visible_rect().size
		sky_mat.set_shader_parameter("aspect", s.x / maxf(1.0, s.y))


# ---------------------------------------------------------------- save data

func _load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		best_skips = int(cf.get_value("best", theme_cfg["id"], 0))
		unlocked = int(cf.get_value("progress", "unlocked", 1))


func _save() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("best", theme_cfg["id"], best_skips)
	cf.set_value("progress", "unlocked", unlocked)
	cf.save(SAVE_PATH)


# ---------------------------------------------------------------- input

func _hit(c: Control, pos: Vector2) -> bool:
	return c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.index != 0:
			return
		if t.pressed:
			match state:
				State.AIM:
					if _hit(throwable_button, t.position):
						_next_throwable()
						return
					dragging = true
					drag_start = t.position
					drag_samples = [[t.position, _now()]]
				State.FLYING:
					_on_tap()
				State.RESULT:
					if _now() >= result_ready_at:
						if _hit(next_button, t.position):
							_go_to_level(level_index + 1)
						else:
							_reset_throw()
		elif state == State.AIM and dragging:
			dragging = false
			_add_sample(t.position)
			_try_throw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == 0 and dragging and state == State.AIM:
			_add_sample(d.position)
			_update_aim()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _add_sample(pos: Vector2) -> void:
	drag_samples.append([pos, _now()])
	while drag_samples.size() > 2 and _now() - float(drag_samples[1][1]) > FLICK_SAMPLE_TIME:
		drag_samples.pop_front()


func _next_throwable() -> void:
	throwable_index = (throwable_index + 1) % Throwables.all().size()
	get_tree().reload_current_scene()


func _go_to_level(i: int) -> void:
	level_index = i % Themes.all().size()
	get_tree().reload_current_scene()


## Finger velocity over the last few hundredths of a second, in screen px/s.
func _flick_velocity() -> Vector2:
	if drag_samples.size() < 2:
		return Vector2.ZERO
	var a: Array = drag_samples[0]
	var b: Array = drag_samples[drag_samples.size() - 1]
	var dt := maxf(float(b[1]) - float(a[1]), 0.016)
	return ((b[0] as Vector2) - (a[0] as Vector2)) / dt


func _launch_velocity() -> Vector2:
	var fv := _flick_velocity()
	if fv.x < 150.0 or fv.length() < FLICK_MIN * 0.6:
		return Vector2.ZERO
	var ang := clampf(fv.angle(), deg_to_rad(-38.0), deg_to_rad(18.0))
	var k := clampf((fv.length() - FLICK_MIN) / (FLICK_MAX - FLICK_MIN), 0.0, 1.0)
	var speed := lerpf(MIN_SPEED, MAX_SPEED, sqrt(k)) * float(thr["speed"])
	return Vector2.from_angle(ang) * speed


func _update_aim() -> void:
	# The stone follows the finger a little while winding up
	var offset := (drag_samples[drag_samples.size() - 1][0] as Vector2) - drag_start
	stone.position = START_POS + (offset / BASE_ZOOM).limit_length(45.0)
	var v := _launch_velocity()
	aim.active = v != Vector2.ZERO
	if aim.active:
		var pts := PackedVector2Array()
		var p := stone.position
		var vv := v
		var dt := 1.0 / 60.0
		var impact_angle := 90.0
		for i in 200:
			vv.y += gravity * dt
			p += vv * dt
			if p.y >= WATER_Y:
				impact_angle = rad_to_deg(atan2(vv.y, absf(vv.x)))
				break
			if i % 3 == 0:
				pts.append(p)
		aim.points = pts.slice(0, int(ceil(pts.size() * 0.5)))
		aim.good = impact_angle < SKIP_MAX_ANGLE
		aim.power = clampf(v.length() / MAX_SPEED, 0.0, 1.0)
		aim.origin = stone.position
	aim.queue_redraw()


func _try_throw() -> void:
	var v := _launch_velocity()
	aim.active = false
	aim.queue_redraw()
	if v == Vector2.ZERO:
		# Not a flick: put the stone back
		var tw := create_tween()
		tw.tween_property(stone, "position", START_POS, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	vel = v
	state = State.FLYING
	skips = 0
	combo = 0
	first_contact = true
	tap_time = -100.0
	last_contact_time = -100.0
	late_tap_open = false
	max_x = stone.position.x
	first_throw_done = true
	throwable_button.visible = false
	stone.spin_speed = 24.0
	_shake(0.15)
	Input.vibrate_handheld(15)


## Seconds until the stone touches the liquid, or -1 if it is going up / far away.
func _time_to_impact() -> float:
	if state != State.FLYING:
		return -1.0
	var y0 := stone.position.y - WATER_Y
	var disc := vel.y * vel.y - 2.0 * gravity * y0
	if disc < 0.0:
		return -1.0
	return (-vel.y + sqrt(disc)) / gravity


func _on_tap() -> void:
	# Late tap: the stone just touched the liquid, upgrade that skip
	if late_tap_open and game_time - last_contact_time <= LATE_WINDOW:
		late_tap_open = false
		_apply_tap_bonus(game_time - last_contact_time <= PERFECT_WINDOW * 0.6)
		return
	var t := _time_to_impact()
	if t >= 0.0 and t <= EARLY_LIMIT:
		tap_time = game_time
	else:
		_float_text("TOO EARLY", stone.position + Vector2(0, -40), Color(1, 1, 1, 0.8), 30)
		combo = 0


func _apply_tap_bonus(perfect: bool) -> void:
	var t_keep: float = float(theme_cfg["keep"]) * float(thr["keep"])
	var t_bounce: float = float(theme_cfg["bounce"]) * float(thr["bounce"])
	var keep := minf(0.96 * t_keep, 0.99) if perfect else minf(0.88 * t_keep, 0.95)
	var bounce := minf(0.78 * t_bounce, 0.92) if perfect else minf(0.66 * t_bounce, 0.85)
	vel.x = maxf(vel.x, pre_contact_vel.x * keep)
	vel.y = minf(vel.y, minf(-absf(pre_contact_vel.y) * bounce, (-430.0 if perfect else -340.0) * sqrt(t_bounce)))
	if perfect:
		_perfect_fx()
	else:
		_good_fx()


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_update_time_scale(real_dt)
	game_time += delta
	if autoplay and state == State.FLYING and tap_time < 0.0:
		var ti := _time_to_impact()
		if ti >= 0.0 and ti <= 0.03:
			_on_tap()
	match state:
		State.FLYING:
			_update_flight(delta)
		State.SINKING:
			_update_sink(delta)
	_update_cue()
	_update_camera(real_dt)
	_update_hud(real_dt)


func _update_flight(delta: float) -> void:
	var steps := 4
	var dt := delta / steps
	for i in steps:
		vel.y += gravity * dt
		stone.position += vel * dt
		if stone.position.y >= WATER_Y and vel.y > 0.0:
			stone.position.y = WATER_Y
			_on_water_contact()
			if state != State.FLYING:
				break
	if state == State.FLYING:
		stone.rotation = lerp_angle(stone.rotation, vel.angle() * 0.4, minf(1.0, 12.0 * delta))
		stone.spin_speed = 12.0 + vel.x * 0.02
	max_x = maxf(max_x, stone.position.x)
	trail.add_point(stone.position)
	while trail.get_point_count() > 22:
		trail.remove_point(0)


func _update_cue() -> void:
	var t := _time_to_impact()
	cue.active = t >= 0.0 and t <= CUE_LEAD and vel.y > 0.0
	if cue.active:
		cue.time_left = t
		cue.target = Vector2(stone.position.x + vel.x * t, WATER_Y)
	cue.queue_redraw()


func _on_water_contact() -> void:
	var ang := rad_to_deg(atan2(vel.y, absf(vel.x)))
	var since_tap := game_time - tap_time
	var timing := 0  # 0 = no tap, 1 = good, 2 = perfect
	if since_tap >= 0.0 and since_tap <= EARLY_LIMIT:
		# since_tap is how long before contact the player tapped
		var err := since_tap
		if err <= PERFECT_WINDOW:
			timing = 2
		elif err <= GOOD_WINDOW:
			timing = 1
	tap_time = -100.0

	var max_angle := PERFECT_SAVE_ANGLE if timing == 2 else SKIP_MAX_ANGLE
	if vel.x <= MIN_SKIP_VX or ang >= max_angle:
		var msg := ""
		if skips == 0:
			msg = "TOO STEEP!" if ang >= max_angle else "TOO SLOW!"
		_sink(msg)
		return

	var q := 1.0 - clampf(ang / SKIP_MAX_ANGLE, 0.0, 1.0)
	skips += 1
	pre_contact_vel = vel
	var t_keep: float = float(theme_cfg["keep"]) * float(thr["keep"])
	var t_bounce: float = float(theme_cfg["bounce"]) * float(thr["bounce"])
	match timing:
		2:
			vel.x *= minf(0.96 * t_keep, 0.99)
			vel.y = minf(-absf(vel.y) * minf(0.78 * t_bounce, 0.92), -430.0 * sqrt(t_bounce))
		1:
			vel.x *= minf(0.88 * t_keep, 0.95)
			vel.y = minf(-absf(vel.y) * minf(0.66 * t_bounce, 0.85), -340.0 * sqrt(t_bounce))
		_:
			vel.x *= minf(lerpf(0.62, 0.72, q) * t_keep, 0.8)
			vel.y = minf(-absf(vel.y) * minf(lerpf(0.45, 0.6, q) * t_bounce, 0.75), -230.0 * sqrt(t_bounce))

	var strength := clampf(vel.x / MAX_SPEED, 0.15, 1.0)
	_spawn_splash(stone.position, strength, false)
	ripples.add(stone.position, 30.0 + 70.0 * strength)
	_squash_stone()
	_pop_skip_label()
	_shake(0.18 + 0.25 * strength)
	match timing:
		2:
			_perfect_fx()
		1:
			_good_fx()
		_:
			combo = 0
			late_tap_open = true
			Input.vibrate_handheld(12)
			if first_contact and q > 0.6:
				_float_text("Nice throw!", stone.position, Color("#b9f6ca"), 34)
	last_contact_time = game_time
	first_contact = false


func _perfect_fx() -> void:
	combo += 1
	late_tap_open = false
	var text := "PERFECT!" if combo < 2 else "PERFECT x%d" % combo
	_float_text(text, stone.position, Color("#ffd166"), 46)
	_hitstop(0.07)
	if combo > 0 and combo % 3 == 0:
		_start_slowmo(0.9, 0.25)
	flash_alpha = 0.28
	_shake(0.25)
	Input.vibrate_handheld(40)
	ripples.add(stone.position, 140.0)


func _good_fx() -> void:
	combo = 0
	late_tap_open = false
	_float_text("GOOD", stone.position, Color("#b9f6ca"), 38)
	Input.vibrate_handheld(22)


func _squash_stone() -> void:
	stone.scale = Vector2(1.35, 0.6)
	var tw := create_tween()
	tw.tween_property(stone, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _sink(msg: String) -> void:
	state = State.SINKING
	sink_timer = 1.3
	_spawn_splash(stone.position, 0.9, true)
	ripples.add(stone.position, 120.0)
	_shake(0.5)
	Input.vibrate_handheld(60)
	stone.z_index = -1
	stone.spin_speed = 2.0
	vel = Vector2(vel.x * 0.15, 70.0)
	if msg != "":
		_float_text(msg, stone.position, Color("#ff8a80"), 44)


func _update_sink(delta: float) -> void:
	vel.x = move_toward(vel.x, 0.0, 200.0 * delta)
	stone.position += vel * delta
	stone.rotation += delta * 0.8
	stone.modulate.a = maxf(0.0, stone.modulate.a - delta * 0.6)
	if trail.get_point_count() > 0:
		trail.remove_point(0)
	sink_timer -= delta
	if sink_timer <= 0.0:
		_show_result()


func _update_camera(real_dt: float) -> void:
	var target := CAM_HOME
	if state != State.AIM:
		target = Vector2(maxf(CAM_HOME.x, stone.position.x + 110.0), minf(CAM_HOME.y, stone.position.y + 420.0))
	# Fast horizontal follow keeps the stone at about a third of the screen; vertical is softer
	cam.position.x = lerpf(cam.position.x, target.x, minf(1.0, 14.0 * real_dt))
	cam.position.y = lerpf(cam.position.y, target.y, minf(1.0, 6.0 * real_dt))
	var speed_k := clampf(vel.length() / MAX_SPEED, 0.0, 1.0) if state == State.FLYING else 0.0
	var z := BASE_ZOOM * lerpf(1.0, 0.88, speed_k)
	cam.zoom = cam.zoom.lerp(Vector2(z, z), minf(1.0, 2.0 * real_dt))
	trauma = maxf(trauma - real_dt * 1.8, 0.0)
	var s := trauma * trauma
	cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 22.0 * s


func _update_hud(real_dt: float) -> void:
	var meters := int(maxf(0.0, max_x - START_POS.x) / PX_PER_METER)
	dist_label.text = "%d m" % meters
	best_label.text = "Best: %d skips" % best_skips
	combo_label.text = "COMBO x%d" % combo if combo >= 2 else ""
	hint_time += real_dt
	if first_throw_done:
		hint_label.modulate.a = maxf(0.0, hint_label.modulate.a - real_dt * 1.0)
	else:
		hint_label.modulate.a = 0.65 + 0.35 * sin(hint_time * 3.0)
	if flash_alpha > 0.0:
		flash_alpha = maxf(0.0, flash_alpha - real_dt * 1.4)
	flash_rect.color.a = flash_alpha


# ---------------------------------------------------------------- effects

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
	if hitstop_left > 0.0:
		hitstop_left -= real_dt
		ts = 0.05
	Engine.time_scale = ts


func _make_particles(pos: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = dot_tex
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.color_ramp = splash_ramp
	p.gravity = Vector2(0, 1100)
	p.z_index = 5
	return p


func _emit(p: CPUParticles2D) -> void:
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.5).timeout.connect(p.queue_free)


func _spawn_splash(pos: Vector2, strength: float, big: bool) -> void:
	var mult := 2.0 if big else 1.0
	# Main column
	var column := _make_particles(pos)
	column.amount = int(lerpf(14.0, 36.0, strength) * mult)
	column.lifetime = 0.9
	column.direction = Vector2(0.0, -1.0) if big else Vector2(0.3, -1.0)
	column.spread = 22.0 if big else 30.0
	column.initial_velocity_min = 180.0 * (0.6 + strength) * mult * 0.8
	column.initial_velocity_max = 430.0 * (0.6 + strength) * mult * 0.8
	column.scale_amount_min = 0.25
	column.scale_amount_max = 0.6 * (1.2 if big else 1.0)
	_emit(column)
	# Side spray
	var spray := _make_particles(pos)
	spray.amount = int(lerpf(10.0, 24.0, strength) * mult)
	spray.lifetime = 0.7
	spray.direction = Vector2(0.0, -1.0)
	spray.spread = 75.0
	spray.initial_velocity_min = 120.0
	spray.initial_velocity_max = 300.0 * (0.6 + strength)
	spray.scale_amount_min = 0.12
	spray.scale_amount_max = 0.3
	_emit(spray)


## Pops a short message on screen, just above where the stone is (kept inside the screen).
func _float_text(text: String, pos: Vector2, color: Color, font_size: int) -> void:
	var l := _make_label(int(font_size * 2.2), color)
	l.text = text
	var w := 900.0
	var h := 150.0
	var screen := get_viewport().get_visible_rect().size
	var sp := get_viewport().get_canvas_transform() * pos
	l.size = Vector2(w, h)
	l.position = Vector2(clampf(sp.x - w / 2.0, 20.0, screen.x - w - 20.0), clampf(sp.y - 330.0, 540.0, screen.y - 300.0))
	l.pivot_offset = Vector2(w / 2.0, h / 2.0)
	l.scale = Vector2(0.3, 0.3)
	hud_root.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 120.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.25)
	tw.tween_callback(l.queue_free)


func _pop_skip_label() -> void:
	skip_label.text = str(skips)
	if skip_tween:
		skip_tween.kill()
	skip_label.scale = Vector2(1.6, 1.6)
	skip_tween = create_tween()
	skip_tween.tween_property(skip_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- result / reset

func _show_result() -> void:
	state = State.RESULT
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	hitstop_left = 0.0
	result_ready_at = _now() + 0.5
	var meters := int(maxf(0.0, max_x - START_POS.x) / PX_PER_METER)
	var stars := 0
	for g in theme_cfg["goals"]:
		if skips >= int(g):
			stars += 1
	last_stars = stars
	var new_best := skips > best_skips
	if new_best:
		best_skips = skips
	if stars > 0 and unlocked < level_index + 2:
		unlocked = level_index + 2
	if new_best or stars > 0:
		_save()
	var titles := ["Sunk!", "Good!", "Great!", "Legendary!"]
	result_title.text = "NEW RECORD!" if new_best else String(titles[stars])
	result_body.text = "%d skips   |   %d m" % [skips, meters]
	result_stars.show_stars(stars)
	next_button.visible = unlocked > level_index + 1 and level_index + 1 < Themes.all().size()
	result_panel.visible = true
	result_panel.scale = Vector2(0.7, 0.7)
	result_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(result_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(result_panel, "modulate:a", 1.0, 0.2)


func _reset_throw() -> void:
	state = State.AIM
	vel = Vector2.ZERO
	skips = 0
	max_x = START_POS.x
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	hitstop_left = 0.0
	combo = 0
	dragging = false
	drag_samples = []
	stone.position = START_POS
	stone.scale = Vector2.ONE
	stone.rotation = 0.0
	stone.modulate.a = 1.0
	stone.z_index = 0
	stone.spin_speed = 0.0
	trail.clear_points()
	aim.active = false
	aim.queue_redraw()
	result_panel.visible = false
	throwable_button.visible = true
	skip_label.text = "0"
