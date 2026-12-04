extends Node2D
## The thrown object. Uses art/throwables/<id>_spin.png (8-frame strip) or <id>.png,
## otherwise draws a simple placeholder.
##
## Each throwable has its own feel (scripts/throwables.gd): visual arc shape, squash and
## stretch, wobble, tumble, particles and its own way of sinking. All of it is drawn on top
## of the node's position, which the game moves exactly the same for every throwable, so the
## feel never changes timing or scoring. Optional frames from art pack 8 replace the
## code-driven poses: <id>_squash, <id>_stretch, <id>_happy (512x512). Sinking is always code-driven:
## the drawing goes into the real water (shaders/underwater.gdshader tints and fades the part under it).

const Throwables := preload("res://scripts/throwables.gd")
const Art := preload("res://scripts/art.gd")
const StoneFx := preload("res://scripts/stone_fx.gd")
const UnderwaterShader := preload("res://shaders/underwater.gdshader")

const SPIN_FRAMES := 8
## Seconds the game spends on the sinking moment before the result shows
const SINK_TIME := 1.4
## Water line (world y)
const WATER_Y := 0.0

var rx := 22.0
var ry := 10.0
var base := Color("#8d929c")
var detail := Color("#c4c8cf")
var spin_speed := 0.0
var display_size := 88.0
var tex_side: Texture2D
var tex_spin: Texture2D
var _phase := 0.0

var id := ""
var feel: Dictionary = Throwables.DEFAULT_FEEL
var tex_squash: Texture2D
var tex_stretch: Texture2D
var tex_happy: Texture2D
## Particle sheets by name (null = use the fallback shapes)
var fx_tex: Dictionary = {}
## Fallback particle shapes, set by the game
var dot_tex: Texture2D
var sparkle_tex: Texture2D
## The water's foam color (set by the game): white bubble and droplet art is tinted with it
var water_tint := Color(0.9, 0.97, 1.0)
## The water's own color (set by the game) for the part under the surface while sinking
var water_color := Color(0.3, 0.6, 0.7)
var _water_mat: ShaderMaterial
## Particles are only made when this is set (the ghost never makes any)
var fx_parent: Node

## Hop state from the game, every frame: progress (0..1), its real height, in the air or not
var hop_u := 0.0
var hop_h := 0.0
var airborne := false
var flying_long := false
## Start screen: the stone waits to be thrown
var idle := false

## World-space offset of the drawing from the node (the visual arc, idle and sinking moves)
var vis_offset := Vector2.ZERO
## Squash and stretch: scale delta (x, y) on a spring
var _d := Vector2.ZERO
var _dv := Vector2.ZERO
var _t := 0.0
var _tumble := 0.0
var _rot := 0.0
var _scale := Vector2.ONE
var _alpha := 1.0
var _glow := 0.0
var _squash_t := 0.0
var _stretch_t := 0.0
var _happy_t := 0.0
var _air_t := 0.0
var _doom_t := 0.0
var sinking := false
var sink_t := 0.0
var _sink_fx_done := 0
var _grump_t := 2.5
## What the map's liquid does to this throwable's material (scripts/biomes.gd "react"), empty = nothing
var biome_react: Dictionary = {}
## Thick liquids: the sinking motion runs this many times slower (and so stays shallower)
var sink_slow := 1.0
## The liquid's own particles for this throwable's watery ones (droplets, bubbles): sheet name -> texture.
## Set on maps with their own liquid, so a stone never throws water drops out of lava.
var liquid_swap: Dictionary = {}
const WATERY := ["fx_classic_drops", "fx_pebble_drops", "fx_duck_bubbles", "fx_sink_bubbles"]
## How far the liquid has marked it: coat overlay, tint (red-hot, charred) and melt (droop)
var coat := 0.0
## Touches of the liquid this run: the first skip leaves nothing, so the throw always shows the
## throwable's own art; after that the liquid builds up gently
var biome_touches := 0
## The throwable must stay readable while it skips: the liquid only ever marks it lightly
const COAT_K := 0.5
const COAT_CAP := 0.3
const TINT_CAP := 0.22
const MELT_K := 0.5
var tint := 0.0
var melt := 0.0
var _coat_at_sink := 0.0
var _tint_at_sink := 0.0
var _melt_at_sink := 0.0
## Own random stream: the look never touches the game's random numbers
var _rng := RandomNumberGenerator.new()


func setup(cfg: Dictionary, side: Texture2D, spin: Texture2D) -> void:
	rx = float(cfg["rx"])
	ry = float(cfg["ry"])
	base = cfg["color"]
	detail = cfg["detail"]
	tex_side = side
	tex_spin = spin
	display_size = rx * 4.2
	id = String(cfg.get("id", ""))
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = UnderwaterShader
		_water_mat.set_shader_parameter("water_y", WATER_Y)
		material = _water_mat
	feel = Throwables.feel(id)
	tex_squash = Art.tex(id + "_squash")
	tex_stretch = Art.tex(id + "_stretch")
	tex_happy = Art.tex(id + "_happy")
	fx_tex.clear()
	for k in ["skip_fx", "perfect_fx", "air_fx"]:
		var n := String(feel[k])
		if n != "" and not fx_tex.has(n):
			fx_tex[n] = Art.tex(n)
	fx_tex["fx_sink_bubbles"] = Art.tex("fx_sink_bubbles")
	fx_tex["fx_heart_ring"] = Art.tex("fx_heart_ring")
	reset_feel()
	queue_redraw()


func reset_feel() -> void:
	_d = Vector2.ZERO
	_dv = Vector2.ZERO
	_tumble = 0.0
	_rot = 0.0
	_scale = Vector2.ONE
	_alpha = 1.0
	_glow = 0.0
	_squash_t = 0.0
	_stretch_t = 0.0
	_happy_t = 0.0
	_doom_t = 0.0
	sinking = false
	sink_t = 0.0
	coat = 0.0
	tint = 0.0
	melt = 0.0
	biome_touches = 0
	if _water_mat:
		_water_mat.set_shader_parameter("active", false)
	_apply_material()
	_sink_fx_done = 0
	airborne = false
	flying_long = false
	hop_u = 0.0
	hop_h = 0.0
	vis_offset = Vector2.ZERO


## Where the stone is drawn (world space), for trails and effects that follow it
func drawn_position() -> Vector2:
	return position + vis_offset


# ----------------------------------------------------------------- events from the game

func on_throw() -> void:
	var l := float(feel["launch"])
	_d = Vector2(0.28, -0.22) * l
	_dv = Vector2.ZERO
	_stretch_t = 0.22


## The stone bounced off the water. perfect: a PERFECT hit; heavy: 0..3 slips in a row
func on_skip(perfect: bool, heavy: int) -> void:
	var sq: Vector2 = feel["squash"]
	var k := 1.0 if perfect else 0.8
	# A squash frame from the art already shows the pose: the code adds less on top
	if tex_squash:
		k *= 0.35
	_d = (sq - Vector2.ONE) * k
	_dv = Vector2.ZERO
	_squash_t = 0.1
	_stretch_t = 0.0
	# Land flat: a tumbling throwable straightens up for the contact and PERFECT pose
	_tumble = 0.0
	_happy_t = 0.42 if perfect else 0.0
	if perfect:
		_glow = 1.0
	var at := Vector2(position.x, WATER_Y)
	var sheet := String(feel["skip_fx"])
	var n := int(feel["skip_n"])
	if heavy >= 2:
		n = int(n * 0.6)
	_fx(sheet, at, feel["skip_col"], n, "skip")
	if perfect:
		var ps := String(feel["perfect_fx"])
		if ps != "":
			var mode := "float" if ps in ["fx_hearts", "fx_notes"] else "perfect"
			_fx(ps, at, feel["perfect_col"], int(feel["perfect_n"]), mode)
		if id == "stone_heart" and fx_tex.get("fx_heart_ring"):
			_heart_ring(at + Vector2(0, -40))


## A wasted tap: the stone is doomed and shudders
func on_doomed() -> void:
	_doom_t = 0.35


## The map's liquid and what it does to this material (empty react = the plain look)
func set_biome(react: Dictionary, coat_tex: Texture2D, slow: float) -> void:
	biome_react = react
	sink_slow = maxf(1.0, slow)
	if _water_mat:
		_water_mat.set_shader_parameter("coat_tex", coat_tex)
		_water_mat.set_shader_parameter("use_coat", coat_tex != null)
		if not react.is_empty():
			_water_mat.set_shader_parameter("tint_color", react["tint"])
	coat = 0.0
	tint = 0.0
	melt = 0.0
	biome_touches = 0
	_apply_material()


## One touch of the liquid: the material takes a little more of it (presentation only)
func biome_touch() -> void:
	if biome_react.is_empty():
		return
	biome_touches += 1
	if biome_touches < 2:
		return
	coat = minf(minf(float(biome_react["coat_max"]), COAT_CAP), coat + float(biome_react["coat"]) * COAT_K)
	tint = minf(minf(float(biome_react["tint_max"]), TINT_CAP), tint + float(biome_react["tint_step"]) * COAT_K)
	melt = minf(float(biome_react["melt_max"]) * MELT_K, melt + float(biome_react["melt"]) * MELT_K)
	_apply_material()


func _apply_material() -> void:
	if _water_mat == null:
		return
	_water_mat.set_shader_parameter("coat_amount", coat)
	_water_mat.set_shader_parameter("tint_amount", tint)
	_water_mat.set_shader_parameter("glow", float(biome_react.get("glow", 0.0)) if not biome_react.is_empty() else 0.0)


func on_sink() -> void:
	sinking = true
	sink_t = 0.0
	_coat_at_sink = coat
	_tint_at_sink = tint
	_melt_at_sink = melt
	_sink_fx_done = 0
	_d = Vector2.ZERO
	_dv = Vector2.ZERO
	_water_mat.set_shader_parameter("active", true)
	_water_mat.set_shader_parameter("water_color", water_color)
	var at := Vector2(position.x, WATER_Y)
	match String(feel["sink"]):
		"plunge":
			_fx("fx_sink_bubbles", at, Color(1, 1, 1, 0.9), 14, "bubbles")
		"heart":
			_fx("fx_hearts", at, Color("#ffc2d6"), 4, "float")
		"glow", "golden":
			_fx(String(feel["skip_fx"]), at + Vector2(0, -10), feel["perfect_col"], 8, "perfect")


# ----------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	var phase_mul := float(feel["spin"])
	if spin_speed != 0.0:
		_phase += delta * spin_speed * phase_mul
	_squash_t = maxf(0.0, _squash_t - delta)
	_stretch_t = maxf(0.0, _stretch_t - delta)
	_happy_t = maxf(0.0, _happy_t - delta)
	_doom_t = maxf(0.0, _doom_t - delta)
	_glow = maxf(0.0, _glow - delta * 2.5)

	# Squash/stretch spring toward the flight stretch
	var target := Vector2.ZERO
	if airborne and not sinking:
		var rise := clampf(1.0 - hop_u * 2.2, 0.0, 1.0)
		var st := float(feel["stretch"])
		target = Vector2(st, -st * 0.6) * rise
		if flying_long:
			target = Vector2(st, -st * 0.5) * 1.4
	var acc := (target - _d) * float(feel["k"]) - _dv * float(feel["damp"])
	_dv += acc * delta
	_d += _dv * delta
	_d = _d.clamp(Vector2(-0.7, -0.7), Vector2(0.8, 0.8))

	_scale = Vector2.ONE + _d
	_rot = 0.0
	_alpha = 1.0
	vis_offset = Vector2.ZERO

	if sinking:
		_update_sink(delta)
	elif idle:
		_update_idle()
	else:
		if airborne:
			_update_air(delta)
		else:
			_tumble = lerp_angle(_tumble, 0.0, minf(1.0, 12.0 * delta))
		_rot += _tumble
		if _doom_t > 0.0:
			_rot += sin(_t * 60.0) * 0.12 * (_doom_t / 0.35)
	queue_redraw()


func _update_air(delta: float) -> void:
	# The visual arc: same takeoff and touchdown points, its own height and shape
	if not flying_long and hop_h > 0.0:
		var real := 4.0 * hop_h * hop_u * (1.0 - hop_u)
		var shape := 1.0 - pow(absf(2.0 * hop_u - 1.0), float(feel["arc_pow"]))
		var vis := hop_h * float(feel["arc"]) * shape
		vis_offset.y = -(vis - real)
	var w := float(feel["wobble"])
	if w > 0.0:
		_rot += sin(_t * TAU * float(feel["wobble_hz"])) * w
	var tb := float(feel["tumble"])
	if tb > 0.0:
		_tumble += tb * delta * (1.6 if flying_long else 1.0)
	var fl := float(feel["flop"])
	if fl > 0.0:
		var f := sin(_t * TAU * float(feel["flop_hz"])) * fl
		_scale += Vector2(-f * 0.5, f)
	# Bits left in the air behind it (frisbee air, crystal and gold glints)
	var every := float(feel["air_every"])
	if every > 0.0:
		_air_t -= delta
		if _air_t <= 0.0:
			_air_t = every * (0.6 if flying_long else 1.0)
			_fx(String(feel["air_fx"]), drawn_position(), feel["air_col"], 1, "air")


func _update_idle() -> void:
	var a := float(feel["idle"])
	var hz := float(feel["idle_hz"])
	var s := _t * TAU * 0.4 * hz
	match String(feel["idle_style"]):
		"hop":
			vis_offset.y = -absf(sin(s * 1.5)) * 10.0 * a
			var land := 1.0 - clampf(absf(sin(s * 1.5)) * 6.0, 0.0, 1.0)
			_scale = Vector2(1.0 + 0.12 * land, 1.0 - 0.12 * land)
		"grump":
			# Barely moves, then every few seconds a grumpy little shudder
			_grump_t -= get_process_delta_time()
			if _grump_t < 0.0:
				if _grump_t > -0.35:
					_rot = sin(_t * 45.0) * 0.05
					_scale = Vector2(1.04, 0.96)
				else:
					_grump_t = _rng.randf_range(2.2, 3.6)
			vis_offset.y = 3.0
		"beat":
			# Heartbeat: two quick pulses, then rest
			var b := fposmod(_t * hz, 1.0)
			var p := maxf(0.0, 1.0 - absf(b - 0.08) * 14.0) + 0.7 * maxf(0.0, 1.0 - absf(b - 0.28) * 14.0)
			_scale = Vector2.ONE * (1.0 + 0.09 * p)
		"jiggle":
			var j := sin(_t * 9.0) * 0.04
			_scale = Vector2(1.0 + j, 1.0 - j)
		"spin":
			_phase += get_process_delta_time() * 10.0
		"hover":
			vis_offset.y = -8.0 - sin(s) * 8.0 * a
			_rot = sin(s * 0.7) * 0.08
		"wobble":
			_rot = sin(s * 2.0) * 0.12
		"squish":
			var q := maxf(0.0, sin(s * 1.3))
			_scale = Vector2(1.0 + 0.16 * q * q, 1.0 - 0.18 * q * q)
		"glint":
			var g := fposmod(_t * 0.45, 1.0)
			_glow = maxf(_glow, maxf(0.0, 1.0 - absf(g - 0.1) * 10.0) * 0.8)


## Each throwable goes under in its own way. The game still moves the node down (and a bit
## forward) the same for all; this adds the drawn motion on top.
func _update_sink(delta: float) -> void:
	sink_t += delta
	var t := sink_t / sink_slow
	if not biome_react.is_empty():
		# The liquid takes it over while it goes down: red-hot, charred, frozen, melting...
		var k := clampf(sink_t / 0.9, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		coat = lerpf(_coat_at_sink, maxf(_coat_at_sink, float(biome_react["sink_coat"])), k)
		tint = lerpf(_tint_at_sink, maxf(_tint_at_sink, float(biome_react["sink_tint"])), k)
		melt = lerpf(_melt_at_sink, maxf(_melt_at_sink, float(biome_react["sink_melt"])), k)
		_apply_material()
	# Drawn under the water's surface by the underwater shader: hold the drawing above the water
	z_index = 3
	var x0 := 0.0
	var depth := 0.0  # how deep the drawing is (px below the water line)
	var sway := 0.0
	_alpha = 1.0
	match String(feel["sink"]):
		"calm":
			# Slips in, slows down in the water, tips its nose down
			depth = _drag_depth(t, 120.0, 0.55)
			_rot = 0.5 * clampf(t / 0.5, 0.0, 1.0) + sin(t * 3.0) * 0.06
		"plip":
			# A tiny pebble: in and gone, quickly
			depth = _drag_depth(t, 150.0, 0.28)
			_rot = 0.7 * clampf(t / 0.3, 0.0, 1.0)
			_sink_fx(0.12, "fx_sink_bubbles", Color(1, 1, 1, 0.9), 3)
		"plunge":
			# Heavy: straight down, fast, a big glug of bubbles
			depth = _drag_depth(t, 230.0, 0.42)
			x0 = sin(t * 50.0) * 3.0 * maxf(0.0, 1.0 - t * 3.0)
			_rot = 0.12 * clampf(t / 0.4, 0.0, 1.0)
			_sink_fx(0.2, "fx_sink_bubbles", Color(1, 1, 1, 0.9), 8)
			_sink_fx(0.5, "fx_sink_bubbles", Color(1, 1, 1, 0.8), 6)
		"heart":
			# Drifts down gently, rocking like a falling petal
			depth = _drag_depth(t, 100.0, 0.75)
			sway = 12.0
			_rot = sin(t * 4.2) * 0.28
			_sink_fx(0.45, "fx_hearts", Color("#ffc2d6"), 3, "float")
		"soggy", "soggy_split":
			# Floats on the surface and soaks up water, then sinks swaying side to side
			var float_for := 0.75
			var droop := clampf(t / float_for, 0.0, 1.0)
			if t < float_for:
				depth = -ry * 0.9 + sin(t * 9.0) * 1.5
			else:
				depth = -ry * 0.9 + _drag_depth(t - float_for, 110.0, 0.5)
				sway = 14.0
			_scale = Vector2(1.0 + 0.18 * droop, 1.0 - 0.25 * droop)
			_rot = -0.06 * droop + (sin(t * 5.0) * 0.3 if t >= float_for else 0.0)
			if String(feel["sink"]) == "soggy_split":
				_sink_fx(0.5, String(feel["skip_fx"]), feel["skip_col"], 7, "surface")
			else:
				_sink_fx(0.55, String(feel["skip_fx"]), feel["skip_col"], 3, "surface")
			_sink_fx(0.8, "fx_sink_bubbles", Color(1, 1, 1, 0.85), 4)
		"slot":
			# A record tips onto its edge, then falls like a leaf, swinging side to side
			var e := clampf(t / 0.2, 0.0, 1.0)
			depth = _drag_depth(maxf(0.0, t - 0.1), 120.0, 0.6)
			sway = 18.0
			_rot = lerpf(0.0, 1.1, e * e * (3.0 - 2.0 * e)) + sin(t * 4.5) * 0.35 * e
			_sink_fx(0.4, "fx_notes", Color("#fff3e0"), 1, "float")
		"tumble":
			# Pizza: tumbles end over end as it drifts down, a topping floats away
			depth = _drag_depth(t, 115.0, 0.55)
			sway = 10.0
			_rot = t * 4.0 * (1.0 - clampf(t / 1.4, 0.0, 1.0) * 0.5)
			_sink_fx(0.3, String(feel["skip_fx"]), feel["skip_col"], 2, "surface")
		"flutter":
			# Frisbee: rocks on the surface, then lets go and glides down like a leaf
			var hold := 0.6
			if t < hold:
				depth = -ry * 0.8
				_rot = sin(t * 10.0) * 0.25
			else:
				depth = -ry * 0.8 + _drag_depth(t - hold, 120.0, 0.55)
				sway = 22.0
				_rot = sin(t * 4.0) * 0.45
		"deflate":
			# Duck: bobs back up (it is rubber), lets its air out, then goes under
			var bob := absf(sin(t * 7.5)) * 10.0 * maxf(0.0, 1.0 - t / 0.9)
			if t < 0.9:
				depth = -ry * 0.9 - bob
			else:
				depth = -ry * 0.9 + _drag_depth(t - 0.9, 100.0, 0.45)
			var df := clampf((t - 0.35) / 0.55, 0.0, 1.0)
			_scale = Vector2(1.0 + 0.2 * df, 1.0 - 0.5 * df)
			_rot = sin(t * 18.0) * 0.06 * df
			_sink_fx(0.4, "fx_duck_bubbles", Color("#e6f9ff"), 4, "bubbles")
			_sink_fx(0.7, "fx_duck_bubbles", Color("#e6f9ff"), 4, "bubbles")
		"glow":
			# Crystal: sinks slowly, glowing and glinting on its way down
			depth = _drag_depth(t, 120.0, 0.65)
			_glow = 0.6 + 0.4 * sin(t * 12.0)
			sway = 6.0
			_rot = 0.25 * clampf(t / 0.6, 0.0, 1.0)
			_sink_fx(0.55, String(feel["skip_fx"]), feel["skip_col"], 4, "perfect")
		"golden":
			# Golden: flips like a coin on its way down
			depth = _drag_depth(t, 120.0, 0.6)
			_scale.x = maxf(0.15, absf(cos(t * 11.0)))
			_glow = 0.5 * absf(sin(t * 11.0))
			_sink_fx(0.5, String(feel["skip_fx"]), feel["skip_col"], 3, "perfect")
	x0 += sin(t * 4.5) * sway * clampf(depth / 40.0, 0.0, 1.0)
	vis_offset = Vector2(x0, WATER_Y + depth - position.y)
	# The game also tilts the node along its path: level the drawing in the water
	_rot -= rotation * clampf(t / 0.15, 0.0, 1.0)
	# Fade out at the very end
	_alpha = clampf((SINK_TIME - t) / 0.3, 0.0, 1.0)


## Depth under water with drag: quick at first, then slowing down (exponential ease)
func _drag_depth(t: float, max_depth: float, tau: float) -> float:
	return max_depth * (1.0 - exp(-maxf(t, 0.0) / tau))


## One-shot particle burst at a moment of the sinking (each moment fires once)
func _sink_fx(at_time: float, sheet: String, color: Color, n: int, mode := "bubbles") -> void:
	var bit := 1 << int(at_time * 20.0)
	if sink_t < at_time or (_sink_fx_done & bit) != 0:
		return
	_sink_fx_done |= bit
	if not fx_tex.has(sheet):
		fx_tex[sheet] = Art.tex(sheet)
	_fx(sheet, Vector2(position.x, WATER_Y), color, n, mode)


func _fx(sheet: String, at: Vector2, color: Color, n: int, mode: String) -> void:
	if fx_parent == null or sheet == "" or n <= 0:
		return
	var tex: Texture2D = fx_tex.get(sheet)
	if sheet in WATERY and not liquid_swap.is_empty():
		var bubbles := sheet.ends_with("bubbles")
		var swap: Texture2D = liquid_swap.get("bubbles" if bubbles else "drops")
		if swap:
			# Fewer and smaller than the throwable's own water drops: they stay out of the way
			StoneFx.burst(fx_parent, at, swap, dot_tex, Color(1, 1, 1, color.a), maxi(1, n / 2), mode, false, 0.55)
		return
	var fb := sparkle_tex if (bool(feel["sparkly"]) and sparkle_tex) else dot_tex
	if sheet in ["fx_hearts", "fx_notes"] and sparkle_tex:
		fb = sparkle_tex
	var white := sheet in StoneFx.WHITE_SHEETS
	if white and tex and color.s < 0.1:
		color = Color(water_tint.lightened(0.35), color.a)
	StoneFx.burst(fx_parent, at, tex, fb, color, n, mode, white)


## The heart stone's PERFECT: a small heart outline that pops open (art: fx_heart_ring)
func _heart_ring(at: Vector2) -> void:
	var tex: Texture2D = fx_tex.get("fx_heart_ring")
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.hframes = 4
	spr.position = at
	spr.scale = Vector2(0.5, 0.5)
	spr.z_index = 5
	fx_parent.add_child(spr)
	var tw := spr.create_tween()
	tw.tween_property(spr, "frame", 3, 0.36)
	tw.parallel().tween_property(spr, "position:y", at.y - 30.0, 0.36)
	tw.tween_property(spr, "modulate:a", 0.0, 0.15)
	tw.tween_callback(spr.queue_free)


# ----------------------------------------------------------------- drawing

func _draw() -> void:
	var ds := display_size
	var rect := Rect2(-ds / 2.0, -ds / 2.0, ds, ds)
	# The offset is in world space; the node itself may be pitched along its path
	var off := vis_offset.rotated(-rotation)
	if melt > 0.0:
		# Soft things droop: wider and lower, sagging toward the liquid
		draw_set_transform(off + Vector2(0, ds * 0.28 * melt).rotated(-rotation), _rot, _scale * Vector2(1.0 + 0.55 * melt, 1.0 - melt))
	else:
		draw_set_transform(off, _rot, _scale)
	var col := Color(1, 1, 1, _alpha)
	if _glow > 0.0:
		col = Color(1.0 + 0.35 * _glow, 1.0 + 0.3 * _glow, 1.0 + 0.2 * _glow, _alpha)
	if _happy_t > 0.0 and _squash_t <= 0.0 and tex_happy:
		draw_texture_rect(tex_happy, rect, false, col)
	elif _squash_t > 0.0 and tex_squash:
		draw_texture_rect(tex_squash, rect, false, col)
	elif (_stretch_t > 0.0 or flying_long) and tex_stretch:
		draw_texture_rect(tex_stretch, rect, false, col)
	elif tex_spin:
		var frame := int(fposmod(_phase, TAU) / TAU * SPIN_FRAMES) % SPIN_FRAMES
		var fw := tex_spin.get_width() / float(SPIN_FRAMES)
		draw_texture_rect_region(tex_spin, rect, Rect2(frame * fw, 0, fw, tex_spin.get_height()), col)
	elif tex_side:
		draw_texture_rect(tex_side, rect, false, col)
	else:
		var s := 1.7
		draw_set_transform(off, _rot, _scale * Vector2(1.0, ry / rx))
		draw_circle(Vector2.ZERO, rx * s + 4.0, Color(base.darkened(0.6), _alpha))
		draw_circle(Vector2.ZERO, rx * s, Color(base, _alpha))
		draw_circle(Vector2(-rx * 0.3, -rx * 0.4), rx * s * 0.45, Color(detail, _alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
