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
##
## In the air every throwable moves through phases: rising, the top of the arc, coming down and
## levelling out just before it touches the liquid. Each one has its own pose style for them
## (feel "pose", see _air_pose), stronger in a FLY and lighter on a normal skip, and every pose
## eases back to level by touchdown, so nothing snaps at the landing. Optional FLY pose art
## (art pack 24): <id>_rise, <id>_glide, <id>_dive (512x512), crossfaded by phase; until it
## arrives the throwable's own spin strip is posed in code.
##
## The pose art has its tilt drawn in (rise nose-up, glide level, dive nose-down). Swapping those
## pictures would make the angle jump, like a photo swapped in. Instead every picture is first
## turned level (its drawn-in tilt and size are measured once by tools/measure_pose_tilts.py into
## scripts/pose_tilts.gd) and then all of them are drawn at ONE shared tilt that follows the arc
## continuously: nose-up leaving the water, easing level over the top, nosing down on the way
## down and levelling out again for the touchdown. A change of picture is then only a slow
## crossfade of the drawing, never a change of angle.

const Throwables := preload("res://scripts/throwables.gd")
const Art := preload("res://scripts/art.gd")
const ArtRects := preload("res://scripts/art_rects.gd")
const StoneFx := preload("res://scripts/stone_fx.gd")
const PoseTilts := preload("res://scripts/pose_tilts.gd")
const UnderwaterShader := preload("res://shaders/underwater.gdshader")
const Biomes := preload("res://scripts/biomes.gd")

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
## Optional FLY pose art (art pack 24): rising, top of the arc, coming down
var tex_rise: Texture2D
var tex_glide: Texture2D
var tex_dive: Texture2D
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
## How much of the FLY pose is on (eases in at lift-off and out after the landing)
var _fly_k := 0.0
## Seconds since lift-off (FLY) and the phase of the last air pose (for the art crossfade)
var _fly_t := 0.0
var _pose_w := Vector3.ZERO  # rise, glide, dive weights of the current air pose
## The shared tilt the pose pictures are drawn at (radians, + = nose down), continuous along the arc
var _art_tilt := 0.0
## Measured drawn-in tilt, centre and level size of this look's pose pictures (scripts/pose_tilts.gd)
var _pose_info: Dictionary = {}
## The body's own transform for this frame (position offset, rotation, squash), set in _draw
var _body_xf := Transform2D.IDENTITY
## A little extra reaction after a skip: +1 EARLY (nose dips), -1 LATE (rocks back), 0 PERFECT
var _lean := 0.0
var _lean_t := 0.0
var _perfect_t := 0.0
var _doom_t := 0.0
var sinking := false
var sink_t := 0.0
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

## Pack 31: the map's liquid on the throwable (scripts/biomes.gd WET). While it skips the liquid
## clings only to its lower edge (a wet rim, drawn by the shader) and now and then leaves a drip
## that falls off in the air; it never builds up. While it sinks the liquid takes it over.
var wet_cfg: Dictionary = {}
## How strongly the rim shows now: fresh after a touch, drying back in the air
var wet := 0.0
var _drip_tex: Texture2D
## The drip hanging under it (-1 = none): seconds since it started forming
var _drip_t := -1.0
var _drip_spr: Sprite2D
## Loose drops falling off (or floating up in space): [sprite, velocity]
var _loose: Array = []
## How far the sinking takeover has spread (0..1)
var _cover := 0.0
## Candy: the syrup string between the surface and the sinking throwable
var _string_node: Node2D
var _string_k := 0.0
const DRIP_FORM := 0.42


## art: the picture id prefix (an evolved mastery look "<id>_m<n>", scripts/mastery.gd); "" = the id.
## An evolved look without its own squash / stretch pictures squashes in code instead of borrowing
## the base look's.
## The picture id prefix in use (id, or a mastery look)
var art_id := ""


func setup(cfg: Dictionary, side: Texture2D, spin: Texture2D, art := "") -> void:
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
	if _string_node == null:
		_string_node = Node2D.new()
		_string_node.top_level = true
		_string_node.z_index = 4
		add_child(_string_node)
		_string_node.draw.connect(_draw_string.bind(_string_node))
	feel = Throwables.feel(id)
	var a := id if art == "" else art
	art_id = a
	tex_squash = Art.tex(a + "_squash")
	tex_stretch = Art.tex(a + "_stretch")
	tex_happy = Art.tex(a + "_happy")
	tex_rise = Art.tex(a + "_rise")
	tex_glide = Art.tex(a + "_glide")
	tex_dive = Art.tex(a + "_dive")
	_pose_info = PoseTilts.DATA.get(a, {})
	fx_tex.clear()
	for k in ["skip_fx", "perfect_fx", "air_fx"]:
		var n := String(feel[k])
		if n != "" and not fx_tex.has(n):
			fx_tex[n] = Art.tex(n)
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
	_fly_k = 0.0
	_fly_t = 0.0
	_pose_w = Vector3.ZERO
	_art_tilt = 0.0
	_lean = 0.0
	_lean_t = 0.0
	_perfect_t = 0.0
	sinking = false
	sink_t = 0.0
	coat = 0.0
	tint = 0.0
	melt = 0.0
	biome_touches = 0
	wet = 0.0
	_cover = 0.0
	_string_k = 0.0
	_clear_drips()
	if _water_mat:
		_water_mat.set_shader_parameter("active", false)
	_apply_material()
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


## A FLY starts: a short burst of the stretch pose, then the flight poses take over
func on_liftoff() -> void:
	_stretch_t = 0.32
	_fly_t = 0.0


## The stone bounced off the water. perfect: a PERFECT hit; heavy: 0..3 slips in a row;
## lean: +1 for an EARLY tap, -1 for a LATE one (a small rock of the body, presentation only)
func on_skip(perfect: bool, heavy: int, lean := 0.0) -> void:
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
	_lean = 0.0 if perfect else lean
	_lean_t = 0.0 if perfect else 0.45
	_perfect_t = 0.5 if perfect else 0.0
	if perfect:
		_glow = 1.0
	# No bursts at the skip point: the skip shows only the map's liquid squirting (main.gd _squirt)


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


## Pack 31: the map's liquid art and how it behaves (empty cfg = none, e.g. a map without it)
func set_wet(cfg: Dictionary, art: Dictionary) -> void:
	wet_cfg = cfg
	_drip_tex = art.get("drip")
	if _water_mat:
		var px := display_size / 512.0
		_water_mat.set_shader_parameter("rim_tex", art.get("rim"))
		_water_mat.set_shader_parameter("use_rim", not cfg.is_empty() and art.get("rim") != null)
		_water_mat.set_shader_parameter("rim_px", 96.0 * px)
		_water_mat.set_shader_parameter("rim_inset", 5.0 * px)
		_water_mat.set_shader_parameter("cover_tex", art.get("cover"))
		_water_mat.set_shader_parameter("use_cover", not cfg.is_empty() and art.get("cover") != null)
		_water_mat.set_shader_parameter("cover_scale", 512.0 * px)
		_water_mat.set_shader_parameter("body_r", display_size * 0.42)
		var sk: Dictionary = cfg.get("sink", {})
		_water_mat.set_shader_parameter("cover_mode", int(Biomes.COVER_MODES.get(String(sk.get("mode", "up")), 0)))
		_water_mat.set_shader_parameter("cover_max", float(sk.get("max", 0.8)))
		# The old all-over coat pattern is gone: the liquid shows on the edge (skipping) or takes
		# the throwable over (sinking)
		_water_mat.set_shader_parameter("use_coat", false)
	wet = 0.0
	_cover = 0.0
	_clear_drips()
	_apply_material()


## One touch of the liquid (presentation only). The first skip leaves nothing, so the throw and the
## first hop always show the throwable's own art; after that each touch wets its lower edge afresh
## (never more than one touch's worth) and may leave a drip hanging.
func biome_touch() -> void:
	biome_touches += 1
	if biome_touches < 2:
		return
	if not wet_cfg.is_empty():
		wet = 1.0
		if _drip_t < 0.0 and _drip_tex and _rng.randf() < float(wet_cfg.get("drip", 0.6)):
			_drip_t = 0.0
	if biome_react.is_empty():
		return
	melt = minf(float(biome_react["melt_max"]) * MELT_K, melt + float(biome_react["melt"]) * MELT_K)
	_apply_material()


func _apply_material() -> void:
	if _water_mat == null:
		return
	_water_mat.set_shader_parameter("coat_amount", coat)
	_water_mat.set_shader_parameter("tint_amount", tint)
	_water_mat.set_shader_parameter("rim_amount", wet * float(wet_cfg.get("rim", 0.8)) if not sinking else wet * 0.5)
	_water_mat.set_shader_parameter("cover_amount", _cover)
	_water_mat.set_shader_parameter("glow", float(biome_react.get("glow", 0.0)) if not biome_react.is_empty() else 0.0)


func on_sink() -> void:
	sinking = true
	sink_t = 0.0
	_coat_at_sink = coat
	_tint_at_sink = tint
	_melt_at_sink = melt
	_cover = 0.0
	# A hanging drip lets go as it goes under
	if _drip_t >= 0.0:
		_drip_t = DRIP_FORM
	_d = Vector2.ZERO
	_dv = Vector2.ZERO
	_water_mat.set_shader_parameter("active", true)
	_water_mat.set_shader_parameter("water_color", water_color)
	# No particles of its own: going under, only the liquid answers (main.gd _sink_splash). Each
	# throwable keeps its own way of moving down (below)


# ----------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	# The spin strip turns at the throwable's own speed, and at its own FLY speed in a flight
	var phase_mul := float(feel["spin"]) * lerpf(1.0, float(feel["fly_spin"]), _fly_k)
	if sinking:
		# Ice: it stiffens and stops turning as the frost takes it
		phase_mul *= 1.0 - float(wet_cfg.get("sink", {}).get("still", 0.0)) * _cover
	if spin_speed != 0.0:
		_phase += delta * spin_speed * phase_mul
	_squash_t = maxf(0.0, _squash_t - delta)
	_stretch_t = maxf(0.0, _stretch_t - delta)
	_happy_t = maxf(0.0, _happy_t - delta)
	_doom_t = maxf(0.0, _doom_t - delta)
	_lean_t = maxf(0.0, _lean_t - delta)
	_perfect_t = maxf(0.0, _perfect_t - delta)
	_glow = maxf(0.0, _glow - delta * 2.5)
	_update_wet(delta)
	# The FLY pose eases in over the lift-off and out over the first hop after the landing
	_fly_k = move_toward(_fly_k, 1.0 if (flying_long and airborne) else 0.0, delta * (3.0 if flying_long else 2.5))
	if flying_long:
		_fly_t += delta
	_pose_mix()

	# Squash/stretch spring toward the flight stretch
	var target := Vector2.ZERO
	if airborne and not sinking:
		var rise := clampf(1.0 - hop_u * 2.2, 0.0, 1.0)
		var st := float(feel["stretch"])
		target = Vector2(st, -st * 0.6) * rise
		if flying_long:
			# Stretched only while it shoots up; the flight poses shape it from there on
			target = Vector2(st, -st * 0.5) * 1.4 * clampf(1.0 - hop_u * 2.5, 0.0, 1.0)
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
		if _lean_t > 0.0:
			# EARLY: the nose dips as it leaves; LATE: it rocks back, then settles
			var lk := _lean_t / 0.45
			_rot += _lean * 0.16 * sin(PI * (1.0 - lk)) * lk
		if _doom_t > 0.0:
			_rot += sin(_t * 60.0) * 0.12 * (_doom_t / 0.35)
	queue_redraw()


func _update_air(delta: float) -> void:
	# The visual arc: same takeoff and touchdown points, its own height and shape
	if not flying_long and hop_h > 0.0:
		var real := 4.0 * hop_h * hop_u * (1.0 - hop_u)
		var arc := float(feel["arc"])
		var shape := 1.0 - pow(absf(2.0 * hop_u - 1.0), float(feel["arc_pow"]))
		if bool(feel["glide_down"]) and hop_u > 0.5:
			# Way down: 1 - b v^2 - (1 - b) v^3 leaves the top level and touches down at the
			# classic parabola's slope (4 * hop_h per hop), whatever the arc height
			var v := 2.0 * hop_u - 1.0
			var b := clampf(3.0 - 2.0 / arc, 0.0, 3.0)
			shape = 1.0 - b * v * v - (1.0 - b) * v * v * v
		var vis := hop_h * arc * shape
		vis_offset.y = -(vis - real)
	var w := float(feel["wobble"])
	if w > 0.0:
		_rot += sin(_t * TAU * float(feel["wobble_hz"])) * w
	var tb := float(feel["tumble"])
	if tb > 0.0:
		if flying_long and String(feel["pose"]) == "dart" and hop_u > 0.42:
			# Pizza in a FLY: tumbles on the way up, then lines up tip-first like a dart
			_tumble = lerp_angle(_tumble, 0.0, minf(1.0, 5.0 * delta))
		else:
			_tumble += tb * delta * (1.6 if flying_long else 1.0)
	_air_pose(delta)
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
	# Bits that only come out in a FLY (the record's little notes)
	var fly_every := float(feel["fly_air_every"])
	if flying_long and fly_every > 0.0 and hop_u > 0.12 and hop_u < 0.85:
		_air_t -= delta
		if _air_t <= 0.0:
			_air_t = fly_every
			_fx(String(feel["fly_air_fx"]), drawn_position() + Vector2(-20, -16), feel["perfect_col"], 1, "air")


## Which FLY pose pictures show (rise / glide / dive weights) and the one tilt they are all drawn
## at. The tilt follows the arc continuously, like a real thrown stone: nose-up as it shoots up,
## easing level over the top, nosing down on the way down, levelling out again just before the
## touchdown. The pictures hand over in slow crossfades at the same angle and size, so neither the
## angle nor the outline ever jumps. Once the FLY is over the stone keeps its landing pose while
## the spin strip takes over (as _fly_k fades), so the pose cycle never restarts on the next hop.
func _pose_mix() -> void:
	_pose_w = Vector3.ZERO
	_art_tilt = 0.0
	if _fly_k <= 0.0:
		return
	var u := hop_u if (flying_long and airborne) else 1.0
	var wr := 1.0 - smoothstep(0.14, 0.4, u)
	var wd := smoothstep(0.6, 0.82, u)
	_pose_w = Vector3(wr, 1.0 - wr - wd, wd) * _fly_k
	var s := 1.0 - 2.0 * u  # +1 leaving the water, 0 at the top, -1 touching down
	var up := smoothstep(0.0, 0.85, s)
	var down := smoothstep(0.0, 0.85, -s) * (1.0 - 0.65 * smoothstep(0.84, 0.99, u))
	var g := _pose_tilt("glide")
	_art_tilt = ((_pose_tilt("rise") - g) * up + (_pose_tilt("dive") - g) * down) * _fly_k


## The tilt drawn into a pose picture (0 when it was not measured)
func _pose_tilt(pose: String) -> float:
	var e: Array = _pose_info.get(pose, [])
	return float(e[0]) if e.size() == 3 else 0.0


## The pose in the air, by phase: rising, top of the arc, coming down, levelling out for the
## touchdown. Every throwable has its own style (feel "pose"). The same style runs on every skip,
## lighter, and in full in a FLY. All of it is drawn on top of the gameplay position.
func _air_pose(_delta: float) -> void:
	var u := hop_u
	var s := 1.0 - 2.0 * u              # +1 leaving the water, 0 at the top, -1 touching down
	var up := clampf(s, 0.0, 1.0)
	var down := clampf(-s, 0.0, 1.0)
	var top := 1.0 - absf(s)
	# Eases in right after takeoff and back to level just before touchdown: no snap at either end
	var env := smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.84, 0.985, u))
	var a := lerpf(float(feel["hop_pose"]), 1.0, _fly_k) * env
	var fly := _fly_k if flying_long else 0.0   # the big FLY-only moves
	var pk := _perfect_t / 0.5                  # 1 right after a PERFECT, fading to 0
	var t := _t
	# With the FLY pose art in, the drawings already tilt: the code adds only a little on top
	var rot0 := _rot
	var scale0 := _scale
	var turn := 0.0  # whole turns (cookie roll, crystal snaps): never toned down
	match String(feel["pose"]):
		"skim":
			# Classic: noses up leaving the water, eases level at the top, noses down coming in
			_rot += (-0.16 * up + 0.2 * down) * a
			_scale *= 1.0 + 0.03 * top * a
		"zip":
			# Tiny Pebble: quick and plucky, sharper pitch and a jittery buzz at the top of a FLY
			_rot += (-0.26 * up + 0.3 * down) * a + sin(t * 38.0) * 0.05 * top * fly
			_scale *= 1.0 + 0.05 * sin(t * 20.0) * fly * top
		"flip":
			# Pancake: like a flip in a pan. In a FLY it turns over once around the top of the arc,
			# then comes down like a soft parachute, its edges flopping
			_rot += (-0.08 * up + 0.1 * down) * a
			if fly > 0.0:
				var k := smoothstep(0.26, 0.62, u)
				_scale.y *= lerpf(1.0, maxf(0.22, absf(cos(TAU * k))), fly * env)
				_scale.x *= 1.0 + 0.1 * down * fly * env
			_scale += Vector2(0.04, -0.05) * sin(t * 11.0) * down * a
		"petal":
			# Heart: beats as it rises, swells at the top, then rocks down like a falling petal
			var beat := fposmod(t * 1.8, 1.0)
			var p := maxf(0.0, 1.0 - absf(beat - 0.1) * 12.0) + 0.6 * maxf(0.0, 1.0 - absf(beat - 0.3) * 12.0)
			_scale *= 1.0 + (0.05 * p * up + 0.1 * smoothstep(0.35, 0.5, u) * (1.0 - smoothstep(0.5, 0.65, u)) * fly) * a
			_rot += (-0.1 * up) * a + sin(t * 4.2) * 0.24 * down * a
			vis_offset.x += sin(t * 4.2 + 0.8) * 10.0 * down * fly * env
		"roll":
			# Cookie: in a FLY it rolls forward once like a little wheel on the way up, then
			# settles flat and drifts down; on a skip it just pitches gently
			_rot += (-0.12 * up + 0.16 * down) * a
			if fly > 0.0:
				turn = TAU * smoothstep(0.04, 0.62, u) * fly
		"dart":
			# Pizza: tumbles on the way up (see _update_air), then dives tip-first, the cheese wobbling
			_rot += (-0.1 * up + 0.42 * down) * a
			_scale += Vector2(-0.03, 0.04) * sin(t * 13.0) * down * a
		"lob":
			# Grumpy Rock: strains on the way up, hangs at the top with a grumpy shudder, then
			# drops nose-first, heavy, and only half levels out for its thud
			var heavy_env := smoothstep(0.0, 0.08, u) * (1.0 - 0.6 * smoothstep(0.86, 0.985, u)) * (1.0 - smoothstep(0.97, 1.0, u))
			var ha := lerpf(float(feel["hop_pose"]), 1.0, _fly_k) * heavy_env
			_rot += (-0.08 * up + 0.34 * down * down) * ha
			_rot += sin(t * 52.0) * 0.035 * pow(top, 6.0) * fly
			_scale *= Vector2(1.0 + 0.04 * up - 0.03 * down, 1.0 - 0.04 * up + 0.05 * down) * 1.0
		"hover":
			# Frisbee: tips up so we see its top while it climbs, floats and gently precesses at the
			# top, glides down nose-high and lifts its nose into a soft flare before the touchdown
			_scale.y *= 1.0 + (0.24 * up + 0.1 * down) * a
			var flare := smoothstep(0.8, 0.93, u) * (1.0 - smoothstep(0.93, 0.99, u))
			_rot += (-0.22 * up - 0.06 * down - 0.14 * flare) * a + sin(t * 3.2) * 0.07 * top * fly
			vis_offset.y += sin(t * 5.0) * 5.0 * top * fly
		"paddle":
			# Squashed Duck: squeezes in little flaps while it climbs, turns around at the top, swings
			# down like a pendulum and puffs out for a belly flop
			var q := maxf(0.0, sin(t * 14.0))
			_scale *= Vector2(1.0 + 0.1 * q * up * a, 1.0 - 0.12 * q * up * a)
			_rot += (-0.12 * up) * a + sin(t * 5.5) * 0.22 * down * a
			var belly := smoothstep(0.86, 0.97, u)
			_scale *= Vector2(1.0 + 0.08 * belly, 1.0 - 0.08 * belly)
		"record":
			# Vinyl Record: always spinning flat like it is playing. Tips up to show its label as it
			# climbs, glides with a slow wobble at the top, dips its front edge coming down, levels
			# out to land flat. Never seen edge-on for more than a blink
			_scale.y *= 1.0 + (0.2 * up + 0.05 * sin(t * 2.6 + 1.0) * top + 0.1 * down) * a
			_rot += (-0.2 * up + 0.22 * down) * a + sin(t * 2.6) * 0.05 * top * fly
		"shard":
			# Crystal Shard: in a FLY it tumbles in sharp snaps (eighth turns) on the way up, glints
			# at the top, then points down like an arrow and straightens for the touchdown
			_rot += (-0.2 * up + 0.5 * down) * a
			if fly > 0.0:
				var ang := TAU * 2.0 * smoothstep(0.03, 0.46, u) / (PI / 4.0)
				var step := floorf(ang) + smoothstep(0.55, 1.0, ang - floorf(ang))
				turn = step * (PI / 4.0) * fly
				_glow = maxf(_glow, 0.7 * pow(top, 8.0) * fly)
		"coin":
			# Golden Stone: flips like a tossed coin on the way up (slowing down), shines at the top,
			# rocks gently on the way down and lands flat
			_rot += (-0.12 * up + 0.16 * down) * a + sin(t * 3.0) * 0.1 * down * fly
			if fly > 0.0:
				var turns := 3.0 * smoothstep(0.02, 0.5, u)
				_scale.x *= lerpf(1.0, maxf(0.18, absf(cos(TAU * turns))), fly)
				_glow = maxf(_glow, 0.6 * pow(top, 10.0) * fly)
		"shuriken":
			# Ninja Star: stays almost level like a thrown star (the spin strip whirls it flat),
			# a small pitch only; in a FLY it slices a little zigzag at the top
			_rot += (-0.08 * up + 0.12 * down) * a
			vis_offset.y += sin(t * 9.0) * 4.0 * top * fly
		"discus":
			# Shield: tips up to show its painted face while it climbs, wobbles slowly at the top
			# like a thrown discus, dips its front edge coming down and lands flat
			_scale.y *= 1.0 + (0.18 * up + 0.06 * down) * a
			_rot += (-0.16 * up + 0.18 * down) * a + sin(t * 2.2) * 0.06 * top * fly
		"shell":
			# Seashell: lifts nose-up as it climbs, then rocks down like a falling leaf
			_rot += (-0.14 * up) * a + sin(t * 3.6) * 0.2 * down * a
			vis_offset.x += sin(t * 3.6 + 0.8) * 8.0 * down * fly * env
	if tex_rise and tex_glide and tex_dive and _fly_k > 0.0:
		var keep := 1.0 - 0.65 * _fly_k
		_rot = rot0 + (_rot - rot0) * keep
		_scale = scale0 + (_scale - scale0) * keep
	_rot += turn
	# PERFECT: a small proud flourish in the throwable's own way, right after the skip
	if pk > 0.0:
		match String(feel["perfect_pose"]):
			"spin":
				_phase += pk * 0.5
			"lift":
				vis_offset.y -= sin(PI * (1.0 - pk)) * 8.0
			"pulse":
				_scale *= 1.0 + 0.1 * sin(PI * (1.0 - pk))
			"jiggle":
				_scale += Vector2(0.06, -0.06) * sin(pk * 25.0) * pk
			"glint":
				_glow = maxf(_glow, pk)
			"nod":
				_rot += sin(pk * 18.0) * 0.06 * pk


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
	var sk: Dictionary = wet_cfg.get("sink", {})
	# Pack 31: the map's liquid takes it over at the map's own pace
	if not sk.is_empty():
		_cover = clampf(sink_t / float(sk.get("time", 1.2)), 0.0, 1.0)
	# Syrup holds it at the surface for a moment before it pulls it under
	var held := float(sk.get("hold", 0.0))
	var t := maxf(0.0, sink_t - held) / sink_slow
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
		"plunge":
			# Heavy: straight down, fast, a big glug of bubbles
			depth = _drag_depth(t, 230.0, 0.42)
			x0 = sin(t * 50.0) * 3.0 * maxf(0.0, 1.0 - t * 3.0)
			_rot = 0.12 * clampf(t / 0.4, 0.0, 1.0)
		"heart":
			# Drifts down gently, rocking like a falling petal
			depth = _drag_depth(t, 100.0, 0.75)
			sway = 12.0
			_rot = sin(t * 4.2) * 0.28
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
		"slot":
			# A record tips onto its edge, then falls like a leaf, swinging side to side
			var e := clampf(t / 0.2, 0.0, 1.0)
			depth = _drag_depth(maxf(0.0, t - 0.1), 120.0, 0.6)
			sway = 18.0
			_rot = lerpf(0.0, 1.1, e * e * (3.0 - 2.0 * e)) + sin(t * 4.5) * 0.35 * e
		"tumble":
			# Pizza: tumbles end over end as it drifts down, a topping floats away
			depth = _drag_depth(t, 115.0, 0.55)
			sway = 10.0
			_rot = t * 4.0 * (1.0 - clampf(t / 1.4, 0.0, 1.0) * 0.5)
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
		"glow":
			# Crystal: sinks slowly, glowing and glinting on its way down
			depth = _drag_depth(t, 120.0, 0.65)
			_glow = 0.6 + 0.4 * sin(t * 12.0)
			sway = 6.0
			_rot = 0.25 * clampf(t / 0.6, 0.0, 1.0)
		"golden":
			# Golden: flips like a coin on its way down
			depth = _drag_depth(t, 120.0, 0.6)
			_scale.x = maxf(0.15, absf(cos(t * 11.0)))
			_glow = 0.5 * absf(sin(t * 11.0))
	if not sk.is_empty():
		var still := float(sk.get("still", 0.0)) * _cover
		sway *= 1.0 - still
		_rot *= 1.0 - 0.7 * still
		depth *= float(sk.get("depth", 1.0))
		if sink_t < held:
			# Held by the syrup: a small bob at the surface
			depth = minf(depth, -ry * 0.3) + sin(sink_t * 14.0) * 1.5
		x0 += float(sk.get("drift", 0.0)) * t
		x0 += sin(sink_t * 38.0) * float(sk.get("shake", 0.0)) * (1.0 - 0.6 * _cover)
		if bool(sk.get("string", false)):
			_string_k = clampf((sink_t - held) / 0.55, 0.0, 1.0)
	x0 += sin(t * 4.5) * sway * clampf(depth / 40.0, 0.0, 1.0)
	vis_offset = Vector2(x0, WATER_Y + depth - position.y)
	# The game also tilts the node along its path: level the drawing in the water
	_rot -= rotation * clampf(t / 0.15, 0.0, 1.0)
	# Fade out at the very end
	_alpha = clampf((SINK_TIME - t) / 0.3, 0.0, 1.0)


## Pack 31: the rim dries back in the air, the drip forms, lets go and falls (or floats up in space)
func _update_wet(delta: float) -> void:
	if wet_cfg.is_empty():
		return
	if not sinking and wet > 0.0:
		var floor_k := float(wet_cfg.get("dry_to", 0.5)) * (0.6 if flying_long else 1.0)
		wet = move_toward(wet, minf(wet, floor_k), delta * 0.6)
	if _water_mat:
		_apply_material()
	if _drip_t >= 0.0:
		_drip_t += delta
		if _drip_t < DRIP_FORM:
			_drip_hang(_drip_t / DRIP_FORM)
		else:
			_drip_let_go()
	var up := bool(wet_cfg.get("float_up", false))
	for i in range(_loose.size() - 1, -1, -1):
		var e: Array = _loose[i]
		var spr: Sprite2D = e[0]
		if not is_instance_valid(spr):
			_loose.remove_at(i)
			continue
		var v: Vector2 = e[1]
		v.y += (-40.0 if up else 900.0) * delta
		e[1] = v
		spr.position += v * delta
		spr.modulate.a -= delta * (0.9 if up else 1.6)
		if spr.modulate.a <= 0.0 or (not up and spr.position.y > WATER_Y):
			spr.queue_free()
			_loose.remove_at(i)
	if _string_node:
		_string_node.queue_redraw()


## Where the drawn throwable's lowest point is (world space), roughly: its picture's used height
func _bottom_point() -> Vector2:
	var t := tex_side
	var frac := 0.5
	if t:
		frac = _used_size(null).y / float(t.get_height())
	return drawn_position() + Vector2(0.0, display_size * 0.5 * frac * _scale.y - display_size * 0.025)


func _drip_sprite() -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = _drip_tex
	spr.hframes = 4
	spr.centered = false
	spr.offset = Vector2(-128.0, -6.0)
	var k := display_size / 512.0
	spr.scale = Vector2(k, k)
	spr.z_index = 4
	return spr


func _drip_hang(k: float) -> void:
	if fx_parent == null:
		return
	if _drip_spr == null or not is_instance_valid(_drip_spr):
		_drip_spr = _drip_sprite()
		fx_parent.add_child(_drip_spr)
	_drip_spr.frame = mini(2, int(k * 3.0))
	_drip_spr.position = _bottom_point()
	_drip_spr.modulate.a = _alpha


func _drip_let_go() -> void:
	_drip_t = -1.0
	if _drip_spr and is_instance_valid(_drip_spr):
		_drip_spr.queue_free()
	_drip_spr = null
	if fx_parent == null or _drip_tex == null:
		return
	var spr := _drip_sprite()
	spr.frame = 3
	# Frame 4's drop sits in the middle of its frame: line it up under where the drip hung
	spr.offset = Vector2(-128.0, -128.0)
	spr.position = _bottom_point()
	fx_parent.add_child(spr)
	var up := bool(wet_cfg.get("float_up", false))
	var v := Vector2(_rng.randf_range(-10.0, 10.0), -25.0 if up else 30.0)
	_loose.append([spr, v])


func _clear_drips() -> void:
	_drip_t = -1.0
	if _drip_spr and is_instance_valid(_drip_spr):
		_drip_spr.queue_free()
	_drip_spr = null
	for e in _loose:
		if is_instance_valid(e[0]):
			(e[0] as Sprite2D).queue_free()
	_loose.clear()
	_string_k = 0.0


## Candy: a syrup string from the surface down to the sinking throwable; it stretches, thins and
## snaps (frame 3 of the drip sheet, stretched)
func _draw_string(node: Node2D) -> void:
	if _string_k <= 0.0 or _string_k >= 1.0 or _drip_tex == null or not sinking:
		return
	var top := Vector2(drawn_position().x, WATER_Y)
	var bot := drawn_position() + Vector2(0.0, -display_size * 0.15)
	if bot.y - top.y < 6.0:
		return
	var w := display_size * 0.12 * (1.0 - 0.6 * _string_k)
	var a := 1.0 - smoothstep(0.75, 1.0, _string_k)
	var xf := node.get_global_transform().affine_inverse()
	var p0 := xf * top
	var p1 := xf * bot
	var region := Rect2(2 * 256 + 128 - 10, 0, 20, 200)
	node.draw_texture_rect_region(_drip_tex, Rect2(p0.x - w / 2.0, p0.y, w, p1.y - p0.y), region, Color(1, 1, 1, a * 0.9))


## Depth under water with drag: quick at first, then slowing down (exponential ease)
func _drag_depth(t: float, max_depth: float, tau: float) -> float:
	return max_depth * (1.0 - exp(-maxf(t, 0.0) / tau))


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
		_body_xf = Transform2D(_rot, _scale * Vector2(1.0 + 0.55 * melt, 1.0 - melt), 0.0, off + Vector2(0, ds * 0.28 * melt).rotated(-rotation))
	else:
		_body_xf = Transform2D(_rot, _scale, 0.0, off)
	draw_set_transform_matrix(_body_xf)
	var col := Color(1, 1, 1, _alpha)
	if _glow > 0.0:
		col = Color(1.0 + 0.35 * _glow, 1.0 + 0.3 * _glow, 1.0 + 0.2 * _glow, _alpha)
	if _happy_t > 0.0 and _squash_t <= 0.0 and tex_happy:
		draw_texture_rect(tex_happy, rect, false, col)
	elif _squash_t > 0.0 and tex_squash:
		draw_texture_rect(tex_squash, rect, false, col)
	elif tex_spin or tex_side:
		_draw_body(rect, col)
		# The stretch pose is a short burst (the throw, the lift-off of a FLY) laid over the body
		# and fading out, never held through a flight
		if _stretch_t > 0.0 and tex_stretch:
			var k := clampf(_stretch_t / 0.14, 0.0, 1.0)
			draw_texture_rect(tex_stretch, rect, false, Color(col, col.a * k))
	else:
		var s := 1.7
		draw_set_transform(off, _rot, _scale * Vector2(1.0, ry / rx))
		draw_circle(Vector2.ZERO, rx * s + 4.0, Color(base.darkened(0.6), _alpha))
		draw_circle(Vector2.ZERO, rx * s, Color(base, _alpha))
		draw_circle(Vector2(-rx * 0.3, -rx * 0.4), rx * s * 0.45, Color(detail, _alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The body in the air or on the water: the spin strip (or side view), and in a FLY the optional
## rise / glide / dive art crossfaded by phase. Every picture is turned level, sized to the same
## outline and drawn at the one shared tilt (_art_tilt), so only the drawing changes during a
## handover. A crossfade never goes see-through: the pose that comes next in time fades in on top
## of the current one, which stays solid underneath.
func _draw_body(rect: Rect2, col: Color) -> void:
	var pose_art := tex_rise != null and tex_glide != null and tex_dive != null
	if not (pose_art and _fly_k > 0.0):
		_draw_layer(null, rect, col)
		return
	var w := _pose_w
	var spin_w := 1.0 - _fly_k
	# In time order: the spin strip hands over to the FLY poses, and takes over again after it
	var layers: Array = [[null, spin_w, "side"], [tex_rise, w.x, "rise"], [tex_glide, w.y, "glide"], [tex_dive, w.z, "dive"]]
	if not flying_long:
		layers = [[tex_rise, w.x, "rise"], [tex_glide, w.y, "glide"], [tex_dive, w.z, "dive"], [null, spin_w, "side"]]
	var a := -1
	var b := -1
	for i in layers.size():
		if a < 0 or float(layers[i][1]) > float(layers[a][1]):
			b = a
			a = i
		elif b < 0 or float(layers[i][1]) > float(layers[b][1]):
			b = i
	if b < 0 or float(layers[b][1]) <= 0.001:
		var only: Array = _pose_data(layers[a][2], layers[a][0])
		_draw_posed(layers[a][0], only, rect, col, only[1], only[2])
		draw_set_transform_matrix(_body_xf)
		return
	var lo := mini(a, b)
	var hi := maxi(a, b)
	var k := float(layers[hi][1]) / (float(layers[lo][1]) + float(layers[hi][1]))
	var d_lo: Array = _pose_data(layers[lo][2], layers[lo][0])
	var d_hi: Array = _pose_data(layers[hi][2], layers[hi][0])
	# Both are drawn at the in-between centre and outline size, so the outlines meet
	var c: Vector2 = (d_lo[1] as Vector2).lerp(d_hi[1], k)
	var sz: Vector2 = (d_lo[2] as Vector2).lerp(d_hi[2], k)
	_draw_posed(layers[lo][0], d_lo, rect, col, c, sz)
	_draw_posed(layers[hi][0], d_hi, rect, Color(col, col.a * clampf(k * 2.0, 0.0, 1.0)), c, sz)
	draw_set_transform_matrix(_body_xf)


## One pose picture (null = the spin strip), turned level and drawn at the shared tilt with its
## drawn part centred on centre and sized to size (both fractions of the picture)
func _draw_posed(tex: Texture2D, data: Array, rect: Rect2, col: Color, centre: Vector2, size: Vector2) -> void:
	var own_c: Vector2 = rect.get_center() + (data[1] as Vector2) * rect.size
	var to_c: Vector2 = rect.get_center() + centre * rect.size
	var sc: Vector2 = size / (data[2] as Vector2).max(Vector2(0.001, 0.001))
	var xf := Transform2D(_art_tilt, to_c) * Transform2D(0.0, sc, 0.0, Vector2.ZERO) \
		* Transform2D(-float(data[0]), Vector2.ZERO) * Transform2D(0.0, -own_c)
	draw_set_transform_matrix(_body_xf * xf)
	_draw_layer(tex, rect, col)


## [drawn-in tilt, centre of the drawn part, its level size] of a pose picture, from
## scripts/pose_tilts.gd; a look that was not measured falls back to level and its used rect
func _pose_data(pose: String, tex: Texture2D) -> Array:
	var e: Array = _pose_info.get(pose, [])
	if e.size() == 3:
		return e
	var t := tex if tex else tex_side
	var full := Vector2(t.get_size()) if t else Vector2.ONE
	return [0.0, Vector2.ZERO, _used_size(tex) / full.max(Vector2.ONE)]


var _used_sizes: Dictionary = {}

## The size of the drawn part of a pose picture (null = the spin strip, counted as the side view)
func _used_size(tex: Texture2D) -> Vector2:
	var t := tex if tex else tex_side
	if t == null:
		return Vector2.ONE
	if not _used_sizes.has(t):
		# From the table made ahead (tools/gen_art_rects.gd): a read-back from the GPU stalls a phone
		var key := t.resource_path.get_file().get_basename()
		if ArtRects.RECT.has(key):
			var r: Array = ArtRects.RECT[key]
			_used_sizes[t] = Vector2(r[2], r[3]).max(Vector2.ONE)
		else:
			var img := t.get_image()
			if img and img.is_compressed():
				img.decompress()
			var used := Vector2(img.get_used_rect().size) if img else Vector2.ONE
			_used_sizes[t] = used.max(Vector2.ONE)
	return _used_sizes[t]


func _draw_layer(tex: Texture2D, rect: Rect2, col: Color) -> void:
	if tex:
		draw_texture_rect(tex, rect, false, col)
	elif tex_spin:
		var frame := int(fposmod(_phase, TAU) / TAU * SPIN_FRAMES) % SPIN_FRAMES
		var fw := tex_spin.get_width() / float(SPIN_FRAMES)
		draw_texture_rect_region(tex_spin, rect, Rect2(frame * fw, 0, fw, tex_spin.get_height()), col)
	elif tex_side:
		draw_texture_rect(tex_side, rect, false, col)
