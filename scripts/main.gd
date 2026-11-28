extends Node2D
## Rock Skippin - ana oyun döngüsü.
## Oynanış: ekrana dokun, parmağını geri çek (sapan gibi), bırak.
## Taş suya ne kadar yatay ve hızlı girerse o kadar çok seker.

const LevelsScript := preload("res://scripts/levels.gd")
const HillsScript := preload("res://scripts/hills.gd")
const CloudsScript := preload("res://scripts/clouds.gd")
const ShoreScript := preload("res://scripts/shore.gd")
const MarkersScript := preload("res://scripts/markers.gd")
const RipplesScript := preload("res://scripts/ripples.gd")
const StoneScript := preload("res://scripts/stone.gd")
const AimScript := preload("res://scripts/aim.gd")
const StarsScript := preload("res://scripts/stars.gd")
const SkyShader := preload("res://shaders/sky.gdshader")
const WaterShader := preload("res://shaders/water.gdshader")

enum State { AIM, FLYING, SINKING, RESULT }

const GRAVITY := 900.0
const WATER_Y := 0.0
const START_POS := Vector2(30, -128)
const MIN_SPEED := 450.0
const MAX_SPEED := 1500.0
const MAX_PULL := 220.0
const SKIP_MAX_ANGLE := 28.0
const PERFECT_ANGLE := 9.0
const MIN_SKIP_VX := 170.0
const PX_PER_METER := 50.0
const SLOWMO_DURATION := 1.0
const CAM_HOME := Vector2(380, -80)
const SAVE_PATH := "user://save.cfg"

var level: Dictionary
var level_index := 0
var state: State = State.AIM
var vel := Vector2.ZERO
var skips := 0
var best_skips := 0
var max_x := 0.0
var aiming := false
var aim_start := Vector2.ZERO
var aim_current := Vector2.ZERO
var trauma := 0.0
var slowmo_left := 0.0
var sink_timer := 0.0
var result_ready_at := 0.0
var first_throw_done := false
var first_contact := true
var flash_alpha := 0.0
var hint_time := 0.0

var world: Node2D
var cam: Camera2D
var stone: Node2D
var trail: Line2D
var ripples: Node2D
var aim: Node2D
var sky_mat: ShaderMaterial
var dot_tex: Texture2D
var splash_ramp: Gradient

var skip_label: Label
var skip_tween: Tween
var dist_label: Label
var best_label: Label
var hint_label: Label
var flash_rect: ColorRect
var result_panel: PanelContainer
var result_title: Label
var result_body: Label
var result_stars: Control


func _ready() -> void:
	randomize()
	level = LevelsScript.all()[level_index]
	_load_save()
	_make_textures()
	_build_background()
	_build_world()
	_build_hud()
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	_reset_throw()


# ---------------------------------------------------------------- kurulum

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

	splash_ramp = Gradient.new()
	splash_ramp.set_color(0, Color(1, 1, 1, 0.95))
	splash_ramp.set_color(1, Color(0.75, 0.93, 1.0, 0.0))


func _build_background() -> void:
	var bg := CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	var sky := ColorRect.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SkyShader
	sky_mat.set_shader_parameter("top_color", level["sky_top"])
	sky_mat.set_shader_parameter("horizon_color", level["sky_horizon"])
	sky_mat.set_shader_parameter("sun_color", level["sun"])
	sky.material = sky_mat
	bg.add_child(sky)


func _add_parallax(node: Node2D, scroll: float, width: float, autoscroll := Vector2.ZERO) -> void:
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(scroll, 1.0)
	p.repeat_size = Vector2(width, 0.0)
	p.repeat_times = 4
	p.autoscroll = autoscroll
	p.add_child(node)
	world.add_child(p)


func _build_world() -> void:
	world = Node2D.new()
	add_child(world)

	var clouds := CloudsScript.new()
	clouds.color = level["clouds"]
	clouds.width = 3000.0
	_add_parallax(clouds, 0.06, 3000.0, Vector2(-10, 0))

	var far := HillsScript.new()
	far.color = level["hills_far"]
	far.width = 2600.0
	far.base_height = 150.0
	far.amp = 55.0
	far.seed_val = 1.3
	_add_parallax(far, 0.15, 2600.0)

	var near := HillsScript.new()
	near.color = level["hills_near"]
	near.tree_color = level["trees"]
	near.width = 2200.0
	near.base_height = 60.0
	near.amp = 30.0
	near.seed_val = 4.1
	near.trees = true
	_add_parallax(near, 0.35, 2200.0)

	var markers := MarkersScript.new()
	markers.start_x = START_POS.x
	markers.px_per_meter = PX_PER_METER
	world.add_child(markers)

	var water := ColorRect.new()
	water.position = Vector2(-3000, WATER_Y - 6.0)
	water.size = Vector2(120000, 900)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wm := ShaderMaterial.new()
	wm.shader = WaterShader
	wm.set_shader_parameter("rect_size", water.size)
	wm.set_shader_parameter("shallow_color", level["water_shallow"])
	wm.set_shader_parameter("deep_color", level["water_deep"])
	water.material = wm
	world.add_child(water)

	var shore := ShoreScript.new()
	shore.rock_color = level["shore"]
	shore.grass_color = level["shore_top"]
	world.add_child(shore)

	ripples = RipplesScript.new()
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
	stone.setup(level["stone"])
	world.add_child(stone)

	aim = AimScript.new()
	world.add_child(aim)

	cam = Camera2D.new()
	cam.position = CAM_HOME
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 5.0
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


func _make_label(size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.12, 0.2, 0.75))
	l.add_theme_constant_override("outline_size", maxi(6, size / 7))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.25))
	l.add_theme_constant_override("shadow_offset_y", 4)
	return l


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	var name_label := _make_label(26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.text = level["name"]
	_anchor(name_label, Vector4(0, 0, 0, 0), Vector4(24, 14, 600, 58))
	root.add_child(name_label)

	skip_label = _make_label(88, Color.WHITE)
	_anchor(skip_label, Vector4(0.5, 0, 0.5, 0), Vector4(-250, 10, 250, 130))
	skip_label.pivot_offset = Vector2(250, 60)
	root.add_child(skip_label)

	dist_label = _make_label(30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_anchor(dist_label, Vector4(1, 0, 1, 0), Vector4(-324, 14, -24, 58))
	root.add_child(dist_label)

	best_label = _make_label(22, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_RIGHT)
	_anchor(best_label, Vector4(1, 0, 1, 0), Vector4(-324, 54, -24, 88))
	root.add_child(best_label)

	hint_label = _make_label(30, Color.WHITE)
	hint_label.text = "Dokun, geri çek ve bırak!"
	_anchor(hint_label, Vector4(0.5, 1, 0.5, 1), Vector4(-420, -96, 420, -36))
	root.add_child(hint_label)

	result_panel = PanelContainer.new()
	result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(result_panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-270, -180, 270, 180))
	result_panel.pivot_offset = Vector2(270, 180)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.13, 0.22, 0.84)
	sb.set_corner_radius_all(30)
	sb.set_content_margin_all(26)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(3)
	result_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(result_panel)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	result_panel.add_child(box)

	result_title = _make_label(50, Color("#ffd166"))
	box.add_child(result_title)
	result_stars = StarsScript.new()
	result_stars.custom_minimum_size = Vector2(300, 100)
	result_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(result_stars)
	result_body = _make_label(28, Color.WHITE)
	box.add_child(result_body)
	var again := _make_label(22, Color(1, 1, 1, 0.7))
	again.text = "Tekrar atmak için dokun"
	box.add_child(again)
	result_panel.visible = false


func _on_resize() -> void:
	var s := get_viewport().get_visible_rect().size
	sky_mat.set_shader_parameter("aspect", s.x / maxf(1.0, s.y))


# ---------------------------------------------------------------- kayıt

func _load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		best_skips = int(cf.get_value("best", "level_%d" % level_index, 0))


func _save() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("best", "level_%d" % level_index, best_skips)
	cf.save(SAVE_PATH)


# ---------------------------------------------------------------- girdi

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.index != 0:
			return
		if t.pressed:
			if state == State.AIM:
				aiming = true
				aim_start = t.position
				aim_current = t.position
				_update_aim()
			elif state == State.RESULT and _now() >= result_ready_at:
				_reset_throw()
		elif state == State.AIM and aiming:
			aiming = false
			_try_throw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == 0 and aiming and state == State.AIM:
			aim_current = d.position
			_update_aim()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _pull_power() -> float:
	return clampf((aim_start - aim_current).length() / MAX_PULL, 0.0, 1.0)


func _launch_velocity() -> Vector2:
	var pull := aim_start - aim_current
	if pull.length() < 4.0:
		return Vector2.ZERO
	var ang := clampf(atan2(pull.y, pull.x), deg_to_rad(-50.0), deg_to_rad(25.0))
	return Vector2.from_angle(ang) * lerpf(MIN_SPEED, MAX_SPEED, _pull_power())


func _update_aim() -> void:
	var power := _pull_power()
	var v := _launch_velocity()
	# Taş sapan gibi geriye çekilir
	if v != Vector2.ZERO:
		stone.position = START_POS - v.normalized() * power * 34.0
	else:
		stone.position = START_POS

	var pts := PackedVector2Array()
	var p := stone.position
	var vv := v
	var dt := 1.0 / 60.0
	var impact_angle := 90.0
	for i in 150:
		vv.y += GRAVITY * dt
		p += vv * dt
		if p.y >= WATER_Y:
			impact_angle = rad_to_deg(atan2(vv.y, absf(vv.x)))
			break
		if i % 3 == 0:
			pts.append(p)
	var shown := int(ceil(pts.size() * 0.6))
	aim.points = pts.slice(0, shown)
	aim.good = impact_angle < SKIP_MAX_ANGLE
	aim.power = power
	aim.origin = stone.position
	aim.active = v != Vector2.ZERO
	aim.queue_redraw()


func _try_throw() -> void:
	var v := _launch_velocity()
	aim.active = false
	aim.queue_redraw()
	if (aim_start - aim_current).length() < 20.0:
		stone.position = START_POS
		return
	vel = v
	state = State.FLYING
	skips = 0
	first_contact = true
	max_x = stone.position.x
	first_throw_done = true
	stone.spin_speed = 22.0
	_shake(0.12)


# ---------------------------------------------------------------- döngü

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	_update_slowmo(real_dt)
	match state:
		State.FLYING:
			_update_flight(delta)
		State.SINKING:
			_update_sink(delta)
	_update_camera(real_dt)
	_update_hud(real_dt)


func _update_flight(delta: float) -> void:
	var steps := 4
	var dt := delta / steps
	for i in steps:
		vel.y += GRAVITY * dt
		stone.position += vel * dt
		if stone.position.y >= WATER_Y and vel.y > 0.0:
			stone.position.y = WATER_Y
			_on_water_contact()
			if state != State.FLYING:
				break
	if state == State.FLYING:
		stone.rotation = lerp_angle(stone.rotation, vel.angle() * 0.45, minf(1.0, 12.0 * delta))
		stone.spin_speed = 10.0 + vel.x * 0.02
	max_x = maxf(max_x, stone.position.x)
	trail.add_point(stone.position)
	while trail.get_point_count() > 26:
		trail.remove_point(0)


func _on_water_contact() -> void:
	var ang := rad_to_deg(atan2(vel.y, absf(vel.x)))
	if vel.x > MIN_SKIP_VX and ang < SKIP_MAX_ANGLE:
		var q := 1.0 - ang / SKIP_MAX_ANGLE
		var perfect := first_contact and ang < PERFECT_ANGLE
		skips += 1
		vel.y = minf(-absf(vel.y) * lerpf(0.5, 0.72, q), -95.0)
		vel.x *= 0.97 if perfect else lerpf(0.8, 0.93, q)
		var strength := clampf(vel.x / MAX_SPEED, 0.15, 1.0)
		_spawn_splash(stone.position, strength, false)
		ripples.add(stone.position, 30.0 + 70.0 * strength)
		_shake(0.22 + 0.3 * strength)
		_pop_skip_label()
		Input.vibrate_handheld(45 if perfect else 18)
		if perfect:
			_float_text("MÜKEMMEL!", stone.position, Color("#ffd166"), 46)
			_start_slowmo()
			flash_alpha = 0.35
		elif first_contact and q > 0.5:
			_float_text("Güzel!", stone.position, Color("#b9f6ca"), 36)
		elif skips % 5 == 0:
			_float_text("%d SEKME!" % skips, stone.position, Color.WHITE, 38)
		first_contact = false
	else:
		var msg := ""
		if skips == 0:
			msg = "ÇOK DİK!" if ang >= SKIP_MAX_ANGLE else "ÇOK YAVAŞ!"
		_sink(msg)


func _sink(msg: String) -> void:
	state = State.SINKING
	sink_timer = 1.4
	_spawn_splash(stone.position, 0.9, true)
	ripples.add(stone.position, 120.0)
	_shake(0.5)
	Input.vibrate_handheld(60)
	stone.z_index = -1
	stone.spin_speed = 2.0
	vel = Vector2(vel.x * 0.15, 70.0)
	if msg != "":
		_float_text(msg, stone.position, Color("#ff8a80"), 42)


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
		target = Vector2(maxf(CAM_HOME.x, stone.position.x + 220.0), minf(CAM_HOME.y, stone.position.y + 40.0))
	cam.position = target
	var speed_k := clampf(vel.length() / MAX_SPEED, 0.0, 1.0) if state == State.FLYING else 0.0
	var z := lerpf(1.0, 0.86, speed_k)
	cam.zoom = cam.zoom.lerp(Vector2(z, z), minf(1.0, 2.0 * real_dt))
	trauma = maxf(trauma - real_dt * 1.6, 0.0)
	var s := trauma * trauma
	cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 24.0 * s


func _update_hud(real_dt: float) -> void:
	var meters := int(maxf(0.0, max_x - START_POS.x) / PX_PER_METER)
	dist_label.text = "%d m" % meters
	best_label.text = "En iyi: %d sekme" % best_skips
	hint_time += real_dt
	if first_throw_done:
		hint_label.modulate.a = maxf(0.0, hint_label.modulate.a - real_dt * 2.0)
	else:
		hint_label.modulate.a = 0.65 + 0.35 * sin(hint_time * 3.0)
	if flash_alpha > 0.0:
		flash_alpha = maxf(0.0, flash_alpha - real_dt * 1.2)
	flash_rect.color.a = flash_alpha


# ---------------------------------------------------------------- efektler

func _shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


func _start_slowmo() -> void:
	slowmo_left = SLOWMO_DURATION


func _update_slowmo(real_dt: float) -> void:
	if slowmo_left <= 0.0:
		return
	slowmo_left -= real_dt
	var k := 1.0 - slowmo_left / SLOWMO_DURATION
	Engine.time_scale = lerpf(0.2, 1.0, clampf((k - 0.35) / 0.65, 0.0, 1.0))
	if slowmo_left <= 0.0:
		Engine.time_scale = 1.0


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
	# Ana su sütunu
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
	# Yanlara saçılan damlalar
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


func _float_text(text: String, pos: Vector2, color: Color, size: int) -> void:
	var l := _make_label(size, color)
	l.text = text
	l.size = Vector2(360, 70)
	l.position = pos + Vector2(-180, -120)
	l.pivot_offset = Vector2(180, 35)
	l.z_index = 20
	l.scale = Vector2(0.3, 0.3)
	world.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.25)
	tw.tween_callback(l.queue_free)


func _pop_skip_label() -> void:
	skip_label.text = str(skips)
	if skip_tween:
		skip_tween.kill()
	skip_label.scale = Vector2(1.6, 1.6)
	skip_tween = create_tween()
	skip_tween.tween_property(skip_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- sonuç / sıfırlama

func _show_result() -> void:
	state = State.RESULT
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	result_ready_at = _now() + 0.5
	var meters := int(maxf(0.0, max_x - START_POS.x) / PX_PER_METER)
	var stars := 0
	for s in level["stars"]:
		if skips >= int(s):
			stars += 1
	var new_best := skips > best_skips
	if new_best:
		best_skips = skips
		_save()
	var titles := ["Battı!", "İyi!", "Harika!", "Efsane!"]
	result_title.text = "YENİ REKOR!" if new_best else titles[stars]
	result_body.text = "%d sekme  •  %d m" % [skips, meters]
	result_stars.show_stars(stars)
	result_panel.visible = true
	result_panel.scale = Vector2(0.7, 0.7)
	result_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(result_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(result_panel, "modulate:a", 1.0, 0.2)


func _reset_throw() -> void:
	state = State.AIM
	aiming = false
	vel = Vector2.ZERO
	skips = 0
	max_x = START_POS.x
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	stone.position = START_POS
	stone.rotation = 0.0
	stone.modulate.a = 1.0
	stone.z_index = 0
	stone.spin_speed = 0.0
	trail.clear_points()
	aim.active = false
	aim.queue_redraw()
	result_panel.visible = false
	skip_label.text = "0"
