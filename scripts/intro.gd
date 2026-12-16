extends CanvasLayer
## Animated opening: the boot splash comes alive, then hands over to the game.
##
## The engine's boot image (art/ui/boot_splash.png) is a still. This layer starts on exactly that
## picture (the elements cut out of it by tools/splash_layers.py, over the clean plate), then
## dissolves each element into the game's own sprite within a few frames and plays it the way the
## game does: Golden and Classic skip on across the lake with the hop poses (rise, glide, dive),
## a squash and the lake's splash frames on every touchdown; Crystal Shard is in a FLY, rising
## with the map's flight trail; the Fishing Cat's boat floats on ahead; the airship drifts. The
## logo then glides onto the menu's logo while the scene fades into the menu. A tap skips it.
##
## It is drawn the way the boot image is drawn (Cover: fill the screen, keep the aspect, crop the
## overflow), so it lines up on every phone shape. Everything is a pure function of time.

signal finished

const DIR := "res://art/ui/intro/"
const W := 1080.0
const H := 1920.0
## Matches application/boot_splash/bg_color, shown only outside the picture
const BG := Color(0.52, 0.82, 0.99)

## When the scene starts fading into the next screen, and how long that takes (seconds)
const PLAY := 1.2
const FADE := 0.5
const SKIP_FADE := 0.18
## How long the cut-outs from the still take to dissolve into the game sprites. The game sprite
## is already fully there underneath, so nothing turns see-through on the way
const SWAP := 0.12
## How long the squash picture shows on a touchdown (the game swaps to it outright)
const SQUASH := 0.08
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

## The still's logo is ui_logo (1024x512) drawn at this scale around this point
const LOGO_TEX_SCALE := 0.642
const LOGO_TEX_CENTER := Vector2(539.5, 407.5)

const SPLASH := "res://art/biomes/lake_morning/fx_lake_morning_splash.png"
const FLY_TRAIL := "res://art/biomes/lake_morning/fx_lake_morning_fly.png"
## Splash sheet: 8 frames of 512 px, contact point (256, 400), played in 0.42 s like the game
const SPLASH_TIME := 0.42

## The skipping stones. Each hop: [start, duration, start x, forward, height]; the first hop is
## already under way at t = 0 so the stone sits exactly where the still has it.
## pose: the game's pose picture the still shows (0 rise, 1 glide, 2 dive); rot: its tilt there.
## ground: centre y when touching the water; water: the water line (splashes).
const STONES := {
	"golden": {
		"tex": "res://art/throwables/obj_golden_stone", "scale": 0.5577, "rot": -6.0,
		"at": Vector2(802.5, 1292.0), "pose": 1, "ground": 1313.6, "water": 1371.0,
		"splash": 0.46,
		# Ahead, smaller with distance: short skips, stays in view on tall phones
		"hops": [[-0.03, 0.5, 798.3, 70.0, 96.0], [0.47, 0.42, 868.3, 30.0, 60.0], [0.89, 0.38, 898.3, 20.0, 38.0],
			[1.27, 0.34, 918.3, 14.0, 24.0]],
			},
	"classic": {
		"tex": "res://art/throwables/stone_classic", "scale": 0.875, "rot": 0.0,
		"at": Vector2(573.0, 1516.0), "pose": 0, "ground": 1560.3, "water": 1637.0,
		"splash": 0.6,
		# Chasing behind: longer skips, catching up
		"hops": [[-0.072, 0.72, 551.0, 220.0, 120.0], [0.648, 0.58, 771.0, 120.0, 80.0], [1.228, 0.48, 891.0, 80.0, 50.0]],
			},
}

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
## Cut-outs from the still (dissolved over SWAP)
var cuts := {}
var homes := {}
## Moving groups: name -> Node2D holding the cut-out and the game sprites
var rigs := {}
## Game sprites that simply replace a cut-out
var plain: Array = []
## Stone pose sprites: name -> [rise, glide, dive, squash]
var poses := {}
var trail: Sprite2D
var crystal_poses: Array = []
var splash_tex: Texture2D
## Splashes: [sprite, born_at, the still's cut-out it replaces or ""]
var splashes: Array = []
var landed := {}


## logo_target: the logo on the screen that opens after the intro (may be null)
func setup(logo_target: Control) -> CanvasLayer:
	target = logo_target
	return self


static func available() -> bool:
	return ResourceLoader.exists(DIR + "intro_plate.png") and ResourceLoader.exists(SPLASH)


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
	splash_tex = load(SPLASH)
	var plate := Sprite2D.new()
	plate.texture = load(DIR + "intro_plate.png")
	plate.centered = false
	stage.add_child(plate)

	# Back to front, as in the still
	_rig_cut("logo", logo_stage)
	_build_airship()
	_build_crystal()
	_build_boat()
	_rig_cut("golden_shadow", stage)
	_build_old_splash("splash_small", Vector2(596.5, 1356.0), 0.54, 5)
	_build_stone("golden")
	_rig_cut("classic_shadow", stage)
	_build_old_splash("splash_big", Vector2(255.0, 1635.0), 0.58, 3)
	_build_stone("classic")

	if target != null:
		target.self_modulate.a = 0.0
	get_viewport().size_changed.connect(_fit)
	_fit()
	_animate(0.0)


## A group at the element's place in the still, holding its cut-out
func _rig_cut(name: String, parent: Node2D, at := Vector2.INF) -> Node2D:
	var r: Rect2 = BOXES[name]
	var rig := Node2D.new()
	rig.position = r.get_center() if at == Vector2.INF else at
	parent.add_child(rig)
	var tex: Texture2D = load(DIR + "intro_%s.png" % name)
	if tex:
		var s := Sprite2D.new()
		s.texture = tex
		s.position = r.get_center() - rig.position
		s.z_index = 3
		rig.add_child(s)
		cuts[name] = s
	rigs[name] = rig
	homes[name] = rig.position
	return rig


## A game sprite placed like the still: the centre of its opaque area on the rig's origin
func _game_sprite(rig: Node2D, path: String, scale_k: float, rot_deg: float, flip := false) -> Sprite2D:
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var s := Sprite2D.new()
	s.texture = tex
	s.flip_h = flip
	var img := tex.get_image()
	var used := img.get_used_rect() if img else Rect2i(Vector2i.ZERO, Vector2i(tex.get_size()))
	var c := Vector2(used.get_center())
	if flip:
		c.x = tex.get_width() - c.x
	s.offset = tex.get_size() * 0.5 - c
	s.scale = Vector2(scale_k, scale_k)
	s.rotation_degrees = rot_deg
	s.modulate.a = 0.0
	rig.add_child(s)
	return s


func _build_airship() -> void:
	var rig := _rig_cut("airship", stage, Vector2(252.0, 781.0))
	var s := _game_sprite(rig, "res://art/obstacles/album/obs_acorn_airship.png", 0.6557, 0.0, true)
	if s:
		plain.append(s)


func _build_boat() -> void:
	var rig := _rig_cut("cat_boat", stage, Vector2(263.0, 1202.5))
	var s := _game_sprite(rig, "res://art/obstacles/obs_rowboat.png", 0.3871, 0.0)
	if s:
		plain.append(s)


func _build_crystal() -> void:
	var rig := _rig_cut("crystal", stage, Vector2(738.0, 763.0))
	var tt: Texture2D = load(FLY_TRAIL)
	if tt:
		# As in the game: the ribbon trails behind the throwable, turned to its flight direction
		trail = Sprite2D.new()
		trail.texture = tt
		trail.offset = Vector2(-tt.get_width() / 2.0 + 70.0, 0.0)
		trail.scale = Vector2(0.4, 0.4)
		trail.modulate.a = 0.0
		rig.add_child(trail)
	for p in ["rise", "glide"]:
		crystal_poses.append(_game_sprite(rig, "res://art/throwables/obj_crystal_shard_%s.png" % p, 0.5746, 5.0))


func _build_stone(name: String) -> void:
	var cfg: Dictionary = STONES[name]
	var rig := _rig_cut(name, stage, cfg["at"])
	var list := []
	for p in ["rise", "glide", "dive", "squash"]:
		list.append(_game_sprite(rig, "%s_%s.png" % [cfg["tex"], p], float(cfg["scale"]), 0.0))
	poses[name] = list


## The splash already in the still: the same picture's frame from the game's splash sheet,
## played on to its end
func _build_old_splash(name: String, contact: Vector2, k: float, frame: int) -> void:
	_rig_cut(name, stage)
	var s := _splash_sprite(contact, k)
	s.frame = frame
	s.modulate.a = 0.0
	stage.add_child(s)
	splashes.append([s, -float(frame) / 8.0 * SPLASH_TIME, name])


func _splash_sprite(contact: Vector2, k: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = splash_tex
	s.hframes = 8
	s.scale = Vector2(k, k)
	s.position = contact + Vector2(0, -(400.0 - 256.0) * k)
	return s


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
		root.modulate.a = 1.0 - _smooth(a)
		_logo_handoff(_smooth(a))
		if a >= 1.0:
			done = true
			if target != null and is_instance_valid(target):
				target.self_modulate.a = 1.0
			finished.emit()
			queue_free()


func _animate(now: float) -> void:
	# The still's cut-outs give way to the game sprites (same place, same shape)
	var swap := _smooth(clampf(now / SWAP, 0.0, 1.0))
	for name in cuts:
		if name != "logo" and not name.ends_with("shadow"):
			cuts[name].modulate.a = 1.0 - swap
	# Under the fading cut-out, the game sprite is solid almost at once
	var under := clampf(now / (SWAP * 0.3), 0.0, 1.0)
	for s in plain:
		s.modulate.a = under

	# Airship: keeps drifting on, a slow sway
	var a: Node2D = rigs["airship"]
	a.position = homes["airship"] + Vector2(26.0 * now, -5.0 * sin(TAU * now / 2.2))
	a.rotation = deg_to_rad(1.5) * sin(TAU * now / 2.2)

	# The cat's boat floats on ahead on the lake, rising and falling with the water
	var b: Node2D = rigs["cat_boat"]
	b.position = homes["cat_boat"] + Vector2(70.0 * now, -3.0 * sin(TAU * now / 1.4))
	b.rotation = deg_to_rad(1.2) * sin(TAU * now / 1.4)

	_crystal(now, under)
	for name in STONES:
		_stone(name, now, under)
	_update_splashes(now, swap)


## Crystal Shard in a FLY: keeps climbing along its flight line, rise pose easing into glide,
## the lake's flight ribbon behind it
func _crystal(now: float, swap: float) -> void:
	var rig: Node2D = rigs["crystal"]
	var v0 := Vector2(150.0, -68.0)
	var g := Vector2(30.0, -24.0)
	rig.position = homes["crystal"] + v0 * now + 0.5 * g * now * now
	var vel := v0 + g * now
	var glide := smoothstep(0.45, 0.7, now)
	if crystal_poses.size() == 2 and crystal_poses[0] and crystal_poses[1]:
		# Rise, then the glide picture once it levels out (swapped outright, like the stones)
		crystal_poses[0].modulate.a = swap if glide < 0.5 else 0.0
		crystal_poses[1].modulate.a = swap if glide >= 0.5 else 0.0
		crystal_poses[1].rotation_degrees = lerpf(5.0, -6.0, glide)
	if trail:
		trail.rotation = vel.angle()
		trail.modulate.a = swap


func _stone(name: String, now: float, swap: float) -> void:
	var cfg: Dictionary = STONES[name]
	var rig: Node2D = rigs[name]
	var hops: Array = cfg["hops"]
	var hop: Array = hops[hops.size() - 1]
	var since := 99.0
	for i in hops.size():
		var h: Array = hops[i]
		var end := float(h[0]) + float(h[1])
		if now >= end:
			since = minf(since, now - end)
			if not landed.has(name + str(i)):
				# Touchdown: the lake's splash where it touched, behind the stone
				landed[name + str(i)] = true
				var back := 60.0 * float(cfg["splash"])
				var s := _splash_sprite(Vector2(float(h[2]) + float(h[3]) - back, float(cfg["water"])), float(cfg["splash"]))
				stage.add_child(s)
				stage.move_child(s, rig.get_index())
				splashes.append([s, end, ""])
		elif hop == hops[hops.size() - 1] and now < end:
			hop = h
	var u := clampf((now - float(hop[0])) / float(hop[1]), 0.0, 1.0)
	var x := float(hop[2]) + float(hop[3]) * u
	var height := float(hop[4]) * 4.0 * u * (1.0 - u)
	var ground := float(cfg["ground"])
	rig.position = Vector2(x, ground - height)
	# Pose by phase: rising, top of the arc, coming down. The pictures swap outright like
	# animation frames (a crossfade between two different drawings shows as a double outline)
	var pose := 0 if u < 0.3 else (1 if u < 0.68 else 2)
	if hop == hops[0] and pose < int(cfg["pose"]):
		pose = int(cfg["pose"])
	var into := smoothstep(0.0, 0.25, now)
	var squash := since < SQUASH and list_has_squash(name)
	var list: Array = poses[name]
	for i in 3:
		if list[i]:
			list[i].modulate.a = swap if (i == pose and not squash) else 0.0
			list[i].rotation_degrees = float(cfg["rot"]) * (1.0 - into)
	if list[3]:
		list[3].modulate.a = swap if squash else 0.0
	# A little extra pitch on top of the pictures ("skim": nose up leaving, nose down coming in)
	var s2 := 1.0 - 2.0 * u
	var env := smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.84, 0.985, u))
	rig.rotation = (-0.07 * clampf(s2, 0.0, 1.0) + 0.09 * clampf(-s2, 0.0, 1.0)) * env * into
	var bump := sin(PI * since / 0.16) * 0.06 if since < 0.16 else 0.0
	rig.scale = Vector2(1.0 + bump, 1.0 - bump)
	if cuts.has(name):
		cuts[name].rotation = -rig.rotation
	# Its shadow stays on the water under it, smaller and fainter the higher it is
	var shadow_name := name + "_shadow"
	if rigs.has(shadow_name):
		var sh: Node2D = rigs[shadow_name]
		var at: Vector2 = cfg["at"]
		sh.position = homes[shadow_name] + Vector2(x - at.x, 0.0)
		var lift := clampf((height - (ground - at.y)) / 150.0, -0.3, 1.0)
		sh.scale = Vector2.ONE * (1.0 - 0.35 * lift)
		sh.modulate.a = clampf(1.0 - 0.6 * lift, 0.0, 1.0)


func list_has_squash(name: String) -> bool:
	return (poses[name] as Array)[3] != null


func _update_splashes(now: float, swap: float) -> void:
	for e in splashes:
		var s: Sprite2D = e[0]
		var age := now - float(e[1])
		s.frame = clampi(int(age / SPLASH_TIME * 8.0), 0, 7)
		var fade := 1.0 - smoothstep(SPLASH_TIME * 0.8, SPLASH_TIME * 1.05, age)
		if String(e[2]) != "":
			# The still's splash dissolves into the same moment of the game's splash
			s.modulate.a = swap * fade
		else:
			s.modulate.a = fade if age >= 0.0 else 0.0


## Glides the logo from where the still has it onto the next screen's logo (u: 0..1)
func _logo_handoff(u: float) -> void:
	if not rigs.has("logo"):
		return
	var s: Node2D = rigs["logo"]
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


static func _smooth(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)
