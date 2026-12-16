extends CanvasLayer
## Animated opening: the boot splash comes alive, then fades into the game.
##
## The engine's boot image (art/ui/boot_splash.png) is a still. This layer is
## built from the very same picture (tools/splash_layers.py cuts each element
## out of it), so its first frame matches the still exactly and the hand-over is
## invisible. It is drawn the way the boot image is drawn (Cover: fill the
## screen, keep the aspect, crop the overflow), so every phone shape lines up.
##
## Motion is kept small: the two stones hop on and splash, the crystal glides,
## the cat's boat bobs, the airship drifts, the logo gives one soft bounce.
## A tap anywhere skips it. While it shows it swallows input.

signal finished

const DIR := "res://art/ui/intro/"
const W := 1080.0
const H := 1920.0
## Matches application/boot_splash/bg_color, shown only outside the picture
const BG := Color(0.52, 0.82, 0.99)

## How long the scene plays before it fades, and the fade lengths (seconds)
const PLAY := 1.6
const FADE := 0.4
const SKIP_FADE := 0.18
## A hitch while the game loads behind must not jump the animation
const MAX_STEP := 1.0 / 30.0

## Layer boxes on the 1080x1920 still (written by tools/splash_layers.py)
const BOXES := {
	"logo": Rect2(222, 248, 636, 318),
	"airship": Rect2(164, 684, 178, 192),
	"crystal": Rect2(474, 690, 378, 210),
	"cat_boat": Rect2(152, 1152, 216, 128),
	"golden_shadow": Rect2(680, 1222, 246, 170),
	"golden": Rect2(680, 1222, 246, 170),
	"splash_small": Rect2(520, 1272, 150, 88),
	"classic_shadow": Rect2(396, 1404, 356, 262),
	"classic": Rect2(396, 1404, 356, 262),
	"splash_big": Rect2(154, 1444, 208, 192),
}

## Two hops per stone: [start, end, height, forward]
const GOLDEN_HOPS := [[0.10, 0.58, 86.0, 14.0], [0.72, 1.10, 44.0, 6.0]]
const CLASSIC_HOPS := [[0.34, 0.86, 96.0, 36.0], [1.00, 1.40, 48.0, 18.0]]

## The still's logo is ui_logo (1024x512) drawn at this scale around this point
const LOGO_TEX_SCALE := 0.642
const LOGO_TEX_CENTER := Vector2(539.5, 407.5)

var t := 0.0
var fade_from := -1.0
var fade_len := FADE
var done := false

var root: Control
var stage: Node2D
## The logo lives above the fading layer: it glides onto the next screen's logo instead of fading
var logo_stage: Node2D
## The logo on the screen underneath (menu or title); hidden until the intro's logo lands on it
var target: Control
var sprites := {}
var homes := {}
## Splashes born on each landing: [sprite, born_at, kind]
var fresh := []


## logo_target: the logo on the screen that opens after the intro (may be null)
func setup(logo_target: Control) -> CanvasLayer:
	target = logo_target
	return self


static func available() -> bool:
	return ResourceLoader.exists(DIR + "intro_plate.png")


func _ready() -> void:
	layer = 120
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(_on_gui_input)
	add_child(root)
	var back := ColorRect.new()
	back.color = BG
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(back)
	stage = Node2D.new()
	root.add_child(stage)
	logo_stage = Node2D.new()
	add_child(logo_stage)
	var plate := Sprite2D.new()
	plate.texture = load(DIR + "intro_plate.png")
	plate.centered = false
	stage.add_child(plate)
	for name in BOXES:
		var tex: Texture2D = load(DIR + "intro_%s.png" % name)
		if tex == null:
			continue
		var r: Rect2 = BOXES[name]
		var s := Sprite2D.new()
		s.texture = tex
		# Splashes and the boat grow from / rock on their water line
		if name.begins_with("splash") or name == "cat_boat":
			s.centered = false
			s.offset = Vector2(-r.size.x * 0.5, -r.size.y)
			s.position = r.position + Vector2(r.size.x * 0.5, r.size.y)
		else:
			s.position = r.get_center()
		if name == "logo":
			logo_stage.add_child(s)
		else:
			stage.add_child(s)
		sprites[name] = s
		homes[name] = s.position
	if target != null:
		target.self_modulate.a = 0.0
	get_viewport().size_changed.connect(_fit)
	_fit()


## Same rule as the boot image's Cover mode
func _fit() -> void:
	var vs := get_viewport().get_visible_rect().size
	var k := maxf(vs.x / W, vs.y / H)
	stage.scale = Vector2(k, k)
	stage.position = (vs - Vector2(W, H) * k) * 0.5
	logo_stage.scale = stage.scale
	logo_stage.position = stage.position


func _on_gui_input(event: InputEvent) -> void:
	var press: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if press:
		skip()
	root.accept_event()


func skip() -> void:
	if fade_from < 0.0:
		fade_from = t
		fade_len = SKIP_FADE


func _process(delta: float) -> void:
	if done:
		return
	t += minf(delta, MAX_STEP)
	_animate(t)
	if fade_from < 0.0 and t >= PLAY:
		fade_from = t
	if fade_from >= 0.0:
		var a := clampf((t - fade_from) / fade_len, 0.0, 1.0)
		root.modulate.a = 1.0 - _ease_in_out(a)
		_logo_handoff(_ease_in_out(a))
		if a >= 1.0:
			done = true
			if target != null and is_instance_valid(target):
				target.self_modulate.a = 1.0
			finished.emit()
			queue_free()


## Everything is a pure function of time: at t = 0 every layer is exactly home
func _animate(now: float) -> void:
	_stone("golden", GOLDEN_HOPS, now, "splash_small")
	_stone("classic", CLASSIC_HOPS, now, "splash_big")
	_old_splash("splash_small", now, 0.0)
	_old_splash("splash_big", now, 0.08)
	_update_fresh(now)
	if sprites.has("crystal"):
		# Keeps gliding the way it points (up and to the right), with a soft sway
		var dir := Vector2(1.0, -0.42).normalized()
		var c: Sprite2D = sprites["crystal"]
		c.position = homes["crystal"] + dir * 46.0 * now + Vector2(0.0, -5.0 * sin(TAU * now / 1.3))
		c.rotation = deg_to_rad(-2.0) * sin(TAU * now / 1.3)
	if sprites.has("airship"):
		var a: Sprite2D = sprites["airship"]
		a.position = homes["airship"] + Vector2(16.0 * now, -6.0 * sin(TAU * now / 1.7))
		a.rotation = deg_to_rad(2.0) * sin(TAU * now / 1.7)
	if sprites.has("cat_boat"):
		var b: Sprite2D = sprites["cat_boat"]
		b.position = homes["cat_boat"] + Vector2(0.0, -3.0 * sin(TAU * now / 1.5))
		b.rotation = deg_to_rad(1.6) * sin(TAU * now / 1.5)
	if sprites.has("logo") and fade_from < 0.0:
		# One soft bounce, then still
		var u := clampf((now - 0.08) / 0.5, 0.0, 1.0)
		var k := 0.035 * sin(PI * u) * (1.0 - u)
		sprites["logo"].scale = Vector2(1.0 + k, 1.0 + k * 0.6)


## Glides the logo from where the still has it onto the next screen's logo (u: 0..1)
func _logo_handoff(u: float) -> void:
	if not sprites.has("logo"):
		return
	var s: Sprite2D = sprites["logo"]
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		s.modulate.a = 1.0 - u
		return
	# Where the target draws ui_logo, in the intro's 1080x1920 space
	var xf := target.get_global_transform_with_canvas()
	var tex_k := minf(target.size.x / 1024.0, target.size.y / 512.0)
	var to_center := (xf * (target.size * 0.5) - stage.position) / stage.scale.x
	var to_scale := tex_k * xf.get_scale().x / stage.scale.x / LOGO_TEX_SCALE
	# The cut-out's centre sits a little off the logo's own centre
	var off: Vector2 = homes["logo"] - LOGO_TEX_CENTER
	s.position = LOGO_TEX_CENTER.lerp(to_center, u) + off * lerpf(1.0, to_scale, u)
	s.scale = Vector2.ONE * lerpf(1.0, to_scale, u)
	s.rotation = lerpf(0.0, xf.get_rotation(), u)


func _stone(name: String, hops: Array, now: float, splash: String) -> void:
	if not sprites.has(name):
		return
	var s: Sprite2D = sprites[name]
	var x := 0.0
	var y := 0.0
	var rot := 0.0
	var sq := Vector2.ONE
	for hop in hops:
		var a: float = hop[0]
		var b: float = hop[1]
		if now >= b:
			x += hop[3]
			# Landing squash, easing back
			var since := now - b
			if since < 0.16:
				var k := sin(PI * since / 0.16) * 0.10
				sq = Vector2(1.0 + k, 1.0 - k)
			_spawn_landing(name, b, splash, homes[name] + Vector2(x, 0.0))
		elif now > a:
			var u := (now - a) / (b - a)
			x += hop[3] * u
			y = -hop[2] * sin(PI * u)
			rot = deg_to_rad(-7.0) * sin(PI * u) * (1.0 - 2.0 * u)
			# A little stretch on the way up
			var st := 0.05 * sin(PI * u)
			sq = Vector2(1.0 - st, 1.0 + st)
			break
		else:
			break
	s.position = homes[name] + Vector2(x, y)
	s.rotation = rot
	s.scale = sq
	var shadow_name := name + "_shadow"
	if sprites.has(shadow_name):
		var sh: Sprite2D = sprites[shadow_name]
		sh.position = homes[shadow_name] + Vector2(x, 0.0)
		var lift := clampf(-y / 150.0, 0.0, 1.0)
		sh.scale = Vector2(1.0 - 0.3 * lift, 1.0 - 0.3 * lift)
		sh.modulate.a = 1.0 - 0.5 * lift


## The splashes already in the picture settle back into the water
func _old_splash(name: String, now: float, delay: float) -> void:
	if not sprites.has(name):
		return
	var u := clampf((now - delay) / 0.45, 0.0, 1.0)
	var s: Sprite2D = sprites[name]
	s.scale = Vector2(1.0 + 0.15 * u, 1.0 - 0.85 * u * u)
	s.modulate.a = 1.0 - u * u


## Each landing raises a fresh copy of the stone's own splash just behind it
func _spawn_landing(stone: String, at: float, kind: String, where: Vector2) -> void:
	var key := "%s@%.2f" % [stone, at]
	for f in fresh:
		if f[3] == key:
			return
	if not sprites.has(kind):
		return
	var src: Sprite2D = sprites[kind]
	var s := Sprite2D.new()
	s.texture = src.texture
	s.centered = false
	s.offset = src.offset
	var r: Rect2 = BOXES[stone]
	# Behind the stone (to its left), on the stone's water line
	var bottom := r.position.y + r.size.y * (0.78 if stone == "golden" else 0.82)
	s.position = Vector2(where.x - r.size.x * 0.56, bottom)
	s.scale = Vector2(0.8, 0.0) if stone == "golden" else Vector2(0.7, 0.0)
	stage.add_child(s)
	stage.move_child(s, sprites[stone].get_index())
	fresh.append([s, at, stone == "golden", key])


func _update_fresh(now: float) -> void:
	for f in fresh:
		var s: Sprite2D = f[0]
		var age: float = now - float(f[1])
		var size: float = 0.8 if f[2] else 0.7
		if age < 0.14:
			var u := age / 0.14
			s.scale = Vector2(size * (0.8 + 0.2 * u), size * _ease_out(u))
			s.modulate.a = 1.0
		else:
			var u := clampf((age - 0.14) / 0.5, 0.0, 1.0)
			s.scale = Vector2(size * (1.0 + 0.1 * u), size * (1.0 - 0.8 * u * u))
			s.modulate.a = 1.0 - u * u


static func _ease_out(u: float) -> float:
	return 1.0 - (1.0 - u) * (1.0 - u)


static func _ease_in_out(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)
