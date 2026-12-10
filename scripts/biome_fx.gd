extends Node2D
## One map's own effects (art packs 15-22, settings in scripts/biomes.gd): the liquid's splash,
## skip marks, rings, drops, hop trail, flight trail, launch, PERFECT bits, EARLY/LATE bits,
## sinking, what the liquid does to each material, floating bits on the surface and the moving
## background props (smoke, lava bombs, fountains, embers...).
##
## main.gd asks it first; when the map has no pack (active == false) every call returns false or
## null and the game uses the shared effects. Purely presentational: it never touches the game.

const Art := preload("res://scripts/art.gd")
const Biomes := preload("res://scripts/biomes.gd")

const WATER_Y := 0.0
## Art pixels to world units (1080 px wide art fills the 720 unit wide view)
const PX := 720.0 / 1080.0
const CELLS := 4

var theme_id := ""
var prof: Dictionary = {}
var active := false
var tex: Dictionary = {}
var cam: Camera2D
## The map's far and mid scenery layers (the moving props live in them, so they scroll and fade along)
var far_layer: Node2D
var mid_layer: Node2D

var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _floaters: Array = []
var _next_floater_x := -INF
var _amb_timers: Array = []

const NAMES := ["splash", "mark", "ring", "perfect_ring", "drops", "trail", "fly", "launch",
	"perfect_bits", "slip_bits", "sink", "sink_bits", "react_rock", "react_gem", "react_food", "react_toy"]


## Pack art that no effect draws any more (a skip only squirts the map's liquid): never loaded
const UNUSED := ["mark", "ring", "perfect_ring", "launch", "perfect_bits", "slip_bits"]


## The art ids setup() loads for a map, for loading them ahead on a background thread
static func art_ids(id: String) -> Array:
	var ids := []
	for n in NAMES:
		if not n in UNUSED:
			ids.append("fx_%s_%s" % [id, n])
	ids.append_array(["coat_" + id, "liq_%s_surface" % id, "liq_%s_floaters" % id])
	for i in range(1, 5):
		ids.append("amb_%s_%d" % [id, i])
	return ids


func setup(id: String, layers: Array, camera: Camera2D) -> void:
	theme_id = id
	cam = camera
	prof = Biomes.profile(id)
	tex.clear()
	for n in NAMES:
		tex[n] = null if n in UNUSED else Art.tex("fx_%s_%s" % [id, n])
	tex["coat"] = Art.tex("coat_" + id)
	tex["surface"] = Art.tex("liq_%s_surface" % id)
	tex["floaters"] = Art.tex("liq_%s_floaters" % id)
	for i in range(1, 5):
		tex["amb_%d" % i] = Art.tex("amb_%s_%d" % [id, i])
	# A profile can switch off pack art that does not read as liquid (use_<name>: false); the shared
	# shape in the map's colors is used instead. The stone must always land on liquid.
	for k in ["splash", "mark", "sink", "surface", "ring", "perfect_ring", "floaters", "launch", "fly"]:
		if not bool(prof.get("use_" + k, true)):
			tex[k] = null
	active = not prof.is_empty() and tex["drops"] != null
	far_layer = layers[0] if layers.size() > 0 else null
	mid_layer = layers[1] if layers.size() > 1 else null
	_amb_timers.clear()
	for a in prof.get("ambient", []):
		# Spinning props stand in place from the start; the rest come and go
		_amb_timers.append(0.0 if String(a["mode"]) == "spin" else _rng.randf_range(0.2, float(a["every"][0])))
	z_index = 1


func t(name: String) -> Texture2D:
	return tex.get(name) if active else null


## Liquid settings for the water shader (empty when the map keeps the classic water)
func apply_water(wm: ShaderMaterial) -> void:
	if not active:
		return
	wm.set_shader_parameter("wave_speed", float(prof["wave_speed"]))
	wm.set_shader_parameter("wave_len", float(prof["wave_len"]))
	wm.set_shader_parameter("wave_amp", float(prof["wave_amp"]))
	wm.set_shader_parameter("tex_speed", float(prof["tex_speed"]))
	var st: Texture2D = tex["surface"]
	if st:
		wm.set_shader_parameter("surface_tex", st)
		wm.set_shader_parameter("use_surface", true)
		wm.set_shader_parameter("surface_size", Vector2(st.get_width(), st.get_height()) * PX)
		wm.set_shader_parameter("surface_line", 24.0 * PX)


const HAZE_SHADER := """
shader_type canvas_item;
uniform vec4 haze : source_color;
uniform float amount = 0.0;
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, haze.rgb, amount);
}
"""


## Pushes the shore layer back with a haze in the map's air color (readability of creatures)
func apply_layers() -> void:
	if not active or not prof.has("mid_haze") or not is_instance_valid(mid_layer) or mid_layer.get_child_count() == 0:
		return
	var sh := Shader.new()
	sh.code = HAZE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	var hz: Array = prof["mid_haze"]
	m.set_shader_parameter("haze", hz[0])
	m.set_shader_parameter("amount", float(hz[1]))
	(mid_layer.get_child(0) as CanvasItem).material = m
	if mid_layer.has_meta("marks"):
		# The shore's landmarks (pier, hut...) get the same haze as the strip they stand on
		(mid_layer.get_meta("marks") as CanvasItem).material = m


# ----------------------------------------------------------------- skip

## The liquid's own splash (replaces the classic one). lean: 1 ahead (EARLY), -1 behind (LATE)
func splash(at: Vector2, strength: float, drops_k := 1.0) -> bool:
	if not active:
		return false
	var d: Array = prof["drops"]
	var up := -160.0 if bool(prof["float_up"]) else float(d[2])
	if tex["splash"] == null:
		# The shared splash shape in the map's colors (main.gd) plus this liquid's own drops
		_burst(tex["drops"], at + Vector2(0, -6), maxi(3, int((6 + 9 * strength) * drops_k * float(d[0]))),
				Vector2(0.15, -1.0), 32.0, 170.0 * float(d[1]), (330.0 * strength + 170.0) * float(d[1]),
				up, float(d[3]), 0.18, 0.3)
		return false
	var sc := (0.42 * strength + 0.18) * 0.62 * float(prof["splash_k"])
	var spr := Sprite2D.new()
	spr.texture = tex["splash"]
	spr.hframes = 8
	spr.scale = Vector2(sc, sc)
	# Contact point of each frame: (256, 400)
	spr.position = at + Vector2(0, -(400.0 - 256.0) * sc)
	spr.z_index = 4
	add_child(spr)
	var tw := spr.create_tween()
	tw.tween_property(spr, "frame", 7, 0.42)
	tw.tween_callback(spr.queue_free)
	_burst(tex["drops"], at + Vector2(0, -6), maxi(2, int((8 + 12 * strength) * drops_k * float(d[0]))),
			Vector2(0.15, -1.0), 38.0, 150.0 * float(d[1]), (300.0 * strength + 140.0) * float(d[1]),
			up, float(d[3]), 0.2, 0.32)
	return true


## The mark a skip leaves on the surface (a cooling crater, a crack star...)
func mark(at: Vector2, strength: float) -> void:
	var mt := t("mark")
	if mt == null:
		return
	# Kept small and faint: the surface around the skip line must stay easy to read
	var sc := 0.2 * (0.75 + 0.35 * strength)
	var spr := Sprite2D.new()
	spr.texture = mt
	spr.scale = Vector2(sc, sc)
	# Surface line of the art: y = 160 of 256
	spr.position = at + Vector2(0, -(160.0 - 128.0) * sc + 2.0)
	spr.modulate.a = 0.65
	add_child(spr)
	var life := float(prof["mark_time"])
	var tw := spr.create_tween()
	tw.tween_property(spr, "modulate", Color(Color(prof["mark_cool"]).lightened(0.25), 0.65), life * 0.6).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(spr, "scale", Vector2(sc * 0.92, sc * 0.85), life)
	tw.tween_property(spr, "modulate:a", 0.0, life * 0.4)
	tw.tween_callback(spr.queue_free)


func ring_tex() -> Texture2D:
	return t("ring")


func ring_flat() -> float:
	return float(prof.get("ring_flat", 1.0))


## The special ring under a PERFECT skip
func perfect_ring(at: Vector2) -> void:
	var rt := t("perfect_ring")
	if rt == null:
		return
	var f := ring_flat()
	var spr := Sprite2D.new()
	spr.texture = rt
	spr.position = at + Vector2(0, 3)
	spr.scale = Vector2(0.05, 0.05 * f)
	add_child(spr)
	var tw := spr.create_tween()
	tw.tween_property(spr, "scale", Vector2(0.42, 0.42 * f), 0.75).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.75).set_ease(Tween.EASE_IN)
	tw.tween_callback(spr.queue_free)


# ----------------------------------------------------------------- air

## One bit of the hop trail (embers, snowflakes, sprinkles...) shed by the stone in the air
func trail_bit(at: Vector2, vel: Vector2) -> void:
	var tt := t("trail")
	if tt == null:
		return
	var spr := Sprite2D.new()
	spr.texture = tt
	spr.hframes = CELLS
	spr.frame = _rng.randi_range(0, CELLS - 1)
	var s := _rng.randf_range(0.14, 0.24)
	spr.scale = Vector2(s, s)
	spr.rotation = _rng.randf_range(-PI, PI)
	spr.position = at + Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8))
	spr.z_index = 3
	add_child(spr)
	var life := _rng.randf_range(0.35, 0.6)
	var drift := Vector2(-vel.x * 0.05, _rng.randf_range(-40.0, -15.0))
	var tw := spr.create_tween().set_parallel(true)
	tw.tween_property(spr, "position", spr.position + drift, life)
	tw.tween_property(spr, "scale", Vector2(s, s) * 0.4, life).set_ease(Tween.EASE_IN)
	tw.tween_property(spr, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.tween_property(spr, "rotation", spr.rotation + _rng.randf_range(-2.0, 2.0), life)
	tw.chain().tween_callback(spr.queue_free)


## The long flight starts: a burst off the surface
func launch(at: Vector2) -> void:
	var lt := t("launch")
	if lt == null:
		return
	var spr := Sprite2D.new()
	spr.texture = lt
	# Surface line of the art: y = 420
	spr.offset = Vector2(0, -(420.0 - 256.0))
	spr.position = at
	spr.scale = Vector2(0.12, 0.12)
	spr.z_index = 4
	add_child(spr)
	var tw := spr.create_tween()
	tw.tween_property(spr, "scale", Vector2(0.48, 0.48), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "modulate:a", 0.0, 0.4)
	tw.tween_callback(spr.queue_free)
	_burst(tex["perfect_bits"], at + Vector2(0, -20), 12, Vector2(0, -1), 70.0, 260.0, 520.0, 900.0, 0.8, 0.2, 0.34)


# ----------------------------------------------------------------- grades

## Celebration bits on a PERFECT (replaces the shared gold sparkles)
func perfect_bits(at: Vector2) -> bool:
	if t("perfect_bits") == null:
		return false
	_burst(tex["perfect_bits"], at + Vector2(0, -20), 10, Vector2(0, -1), 75.0, 170.0, 360.0, 520.0, 0.65, 0.18, 0.3)
	return true


## An EARLY or LATE tap: each liquid answers in its own way (biomes.gd "slip"). EARLY throws it
## forward, LATE back. The word's color already says which one; the bits keep the map's colors
## (never blue or red water).
func slip_bits(at: Vector2, early: bool) -> void:
	if not active:
		return
	var sp: Dictionary = prof.get("slip", {})
	var dir := Vector2(float(sp.get("lean", 0.5)) * (1.0 if early else -1.0), -float(sp.get("rise", 1.0))).normalized()
	var v: Array = sp.get("speed", [70.0, 170.0])
	_burst(tex["slip_bits"], at + Vector2(0, -12), int(sp.get("puffs", 4)), dir, float(sp.get("spread", 50.0)),
			float(v[0]) * 0.6, float(v[1]) * 0.6, -40.0, 0.7, 0.16, 0.26)
	_burst(tex["drops"], at + Vector2(0, -6), int(sp.get("drops", 5)), dir, float(sp.get("spread", 50.0)),
			float(v[0]), float(v[1]), float(sp.get("gravity", 1200.0)), float(sp.get("life", 0.6)), 0.1, 0.18)


## What touching the liquid shakes off this material (smoke from food, red-hot chips from rock...)
func react_bits(at: Vector2, material: String, n: int) -> void:
	var rt := t("react_" + material)
	if rt == null or n <= 0:
		return
	# Small and few: they must never cover the throwable or the spot where it lands
	_burst(rt, at + Vector2(0, -14), maxi(1, n - 1), Vector2(0, -1), 55.0, 90.0, 220.0, 380.0, 0.6, 0.1, 0.17)


# ----------------------------------------------------------------- sinking

func sink(at: Vector2, material: String) -> bool:
	if not active:
		return false
	var dk: Array = prof["drops"]
	_burst(tex["drops"], at + Vector2(0, -6), 7, Vector2(0, -1.0), 35.0, 170.0 * float(dk[1]), 360.0 * float(dk[1]),
			-160.0 if bool(prof["float_up"]) else float(dk[2]), float(dk[3]), 0.16, 0.28)
	var st: Texture2D = tex["sink"]
	if st:
		var sc := 0.42
		var spr := Sprite2D.new()
		spr.texture = st
		spr.hframes = 8
		spr.scale = Vector2(sc, sc)
		# Surface line of each frame: y = 300
		spr.position = at + Vector2(0, -(300.0 - 256.0) * sc)
		spr.z_index = 4
		add_child(spr)
		var tw := spr.create_tween()
		tw.tween_property(spr, "frame", 7, 1.2)
		tw.tween_property(spr, "modulate:a", 0.0, 0.3)
		tw.tween_callback(spr.queue_free)
	var sb: Texture2D = tex["sink_bits"]
	for k in [0.15, 0.55, 0.95]:
		get_tree().create_timer(k).timeout.connect(func() -> void:
			if is_instance_valid(self):
				_burst(sb, at + Vector2(0, -6), 3, Vector2(0, -1), 40.0, 40.0, 120.0, -60.0, 1.1, 0.16, 0.28))
	var react: Dictionary = prof["react"].get(material, {})
	var n := int(react.get("bits", 0))
	get_tree().create_timer(0.35).timeout.connect(func() -> void:
		if is_instance_valid(self):
			react_bits(at, material, n + 2))
	return true


# ----------------------------------------------------------------- particles

func _burst(sheet: Texture2D, at: Vector2, n: int, dir: Vector2, spread: float, vmin: float, vmax: float,
		gravity: float, life: float, smin: float, smax: float, color := Color.WHITE) -> void:
	if sheet == null or n <= 0:
		return
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.z_index = 5
	p.amount = n
	p.texture = sheet
	var mat := CanvasItemMaterial.new()
	mat.particles_animation = true
	mat.particles_anim_h_frames = CELLS
	mat.particles_anim_v_frames = 1
	mat.particles_anim_loop = false
	p.material = mat
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0
	p.lifetime = life
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector2(0, gravity)
	p.damping_min = 20.0
	p.damping_max = 60.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.65, Color(1, 1, 1, 1))
	p.color_ramp = fade
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.5).timeout.connect(p.queue_free)


# ----------------------------------------------------------------- living scenery

func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	_update_floaters(delta)
	_update_ambient(delta)


func _view() -> Vector2:
	if cam == null:
		return Vector2(-400, 1200)
	var half := 360.0 / maxf(0.1, cam.zoom.x) + 160.0
	return Vector2(cam.position.x - half, cam.position.x + half)


## Small things drifting on the surface (crust plates, pumice, bubbles that pop)
func _update_floaters(delta: float) -> void:
	var ft: Texture2D = tex["floaters"]
	if ft == null:
		return
	var v := _view()
	var gap: Array = prof["floater_gap"]
	if _next_floater_x < v.x:
		_next_floater_x = v.x + _rng.randf_range(0.0, float(gap[0]))
	while _next_floater_x < v.y:
		_spawn_floater(_next_floater_x)
		_next_floater_x += _rng.randf_range(float(gap[0]), float(gap[1]))
	var drift := float(prof["floater_drift"])
	for f in _floaters.duplicate():
		var spr: Sprite2D = f["node"]
		if not is_instance_valid(spr):
			_floaters.erase(f)
			continue
		f["x"] += drift * delta
		var bob := sin(_t * 1.3 + float(f["ph"])) * 2.0
		spr.position = Vector2(float(f["x"]), WATER_Y - (190.0 - 128.0) * spr.scale.y + bob + 3.0)
		spr.rotation = sin(_t * 0.9 + float(f["ph"])) * 0.05
		if f.has("pop") and not f.has("popped"):
			f["pop"] -= delta
			if f["pop"] <= 0.0:
				f["popped"] = true
				_pop_bubble(spr)
				_floaters.erase(f)
				# Another one swells up somewhere else, so the surface keeps simmering
				_spawn_floater(_rng.randf_range(v.x + 60.0, v.y - 60.0))
				continue
		if spr.position.x < v.x - 200.0:
			spr.queue_free()
			_floaters.erase(f)


func _spawn_floater(x: float) -> void:
	var spr := Sprite2D.new()
	spr.texture = tex["floaters"]
	spr.hframes = CELLS
	var bubble := int(prof.get("bubble_cell", -1))
	var cells: Array = prof.get("floater_cells", [0, 1, 2, 3])
	spr.frame = int(cells[_rng.randi_range(0, cells.size() - 1)])
	var fs: Array = prof.get("floater_scale", [0.42, 0.6])
	var s := _rng.randf_range(float(fs[0]), float(fs[1]))
	spr.scale = Vector2(s, s)
	spr.modulate.a = float(prof.get("floater_alpha", 1.0))
	spr.flip_h = _rng.randf() < 0.5
	spr.z_index = -1
	add_child(spr)
	var f := {"node": spr, "x": x, "ph": _rng.randf_range(0.0, TAU)}
	if spr.frame == bubble or bool(prof.get("all_bubbles", false)):
		# A bubble swells up and pops after a moment
		var pr: Array = prof.get("bubble_life", [1.2, 3.5])
		f["pop"] = _rng.randf_range(float(pr[0]), float(pr[1]))
		spr.scale = Vector2(s, s) * 0.3
		spr.create_tween().tween_property(spr, "scale", Vector2(s, s), 0.8).set_ease(Tween.EASE_OUT)
	_floaters.append(f)


func _pop_bubble(spr: Sprite2D) -> void:
	var at := Vector2(spr.position.x, WATER_Y - 8.0)
	var tw := spr.create_tween().set_parallel(true)
	tw.tween_property(spr, "scale", spr.scale * 1.35, 0.12)
	tw.tween_property(spr, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(spr.queue_free)
	# The pop's bits match the bubble's size (small bubbles give a tiny, soft pop)
	var k := clampf(spr.scale.x / 0.5, 0.3, 1.0)
	_burst(tex["sink_bits"], at, 2 if k < 0.6 else 3, Vector2(0, -1), 30.0, 20.0, 70.0, -50.0, 0.8, 0.12 * k, 0.22 * k,
			Color(1, 1, 1, 0.8))


## Background props, each one animated by its mode (see biomes.gd "ambient")
func _update_ambient(delta: float) -> void:
	var list: Array = prof.get("ambient", [])
	for i in list.size():
		_amb_timers[i] -= delta
		if _amb_timers[i] > 0.0:
			continue
		var a: Dictionary = list[i]
		_amb_timers[i] = _rng.randf_range(float(a["every"][0]), float(a["every"][1]))
		var at: Texture2D = tex.get("amb_%d" % int(a["n"]))
		var layer := far_layer if String(a["layer"]) == "far" else mid_layer
		if at == null or not is_instance_valid(layer) or layer.get_child_count() == 0:
			continue
		if layer.has_meta("marks") and a.has("at"):
			# The layer tiles a base strip now: points of the old strip's art mean nothing on it.
			# Props tied to a landmark (a crater...) come from that landmark while it is on screen.
			if a.has("mark_at") and String(a["mode"]) == "toss":
				_amb_toss_mark(layer.get_meta("marks"), at, a)
			continue
		match String(a["mode"]):
			"rise":
				_amb_rise(layer, at, a)
			"toss":
				_amb_toss(layer, at, a)
			"spurt":
				_amb_spurt(layer, at, a)
			"drift":
				_amb_drift(layer, at, a)
			"fall":
				_amb_fall(layer, at, a)
			"cross":
				_amb_cross(layer, at, a)
			"twinkle":
				_amb_twinkle(layer, at, a)
			"spin":
				_amb_spin(layer, at, a)
				_amb_timers[i] = INF


## A toss from a point of a landmark (biomes.gd "mark_at": landmark number + points of its art),
## from one of those landmarks that is on screen; nothing when none is
func _amb_toss_mark(marks: Node2D, at: Texture2D, a: Dictionary) -> void:
	var vw := get_viewport_rect().size.x
	var picks: Array = []
	for spr in marks.get_children():
		var ls := spr as Sprite2D
		if ls == null or not ls.has_meta("mark"):
			continue
		var xf := ls.get_global_transform_with_canvas()
		if (xf * Vector2.ZERO).x > vw or (xf * Vector2(ls.texture.get_width(), 0)).x < 0.0:
			continue
		for m in a["mark_at"]:
			if int(m["mark"]) == int(ls.get_meta("mark")):
				for pt in m["at"]:
					picks.append(ls.position + Vector2(float(pt[0]), float(pt[1])) * ls.scale)
	if picks.is_empty():
		return
	var b := a.duplicate()
	b.erase("at")
	_amb_toss(marks, at, b, picks[_rng.randi_range(0, picks.size() - 1)])


## A point of the layer's art (art pixels) in the layer's own space
func _layer_point(layer: Node2D, art_px: Vector2) -> Vector2:
	var spr := layer.get_child(0) as Sprite2D
	return spr.position + art_px * spr.scale


func _pick_at(layer: Node2D, a: Dictionary) -> Vector2:
	var pts: Array = a.get("at", [])
	if pts.is_empty():
		return Vector2(_rng.randf_range(0.0, 720.0), WATER_Y - _rng.randf_range(40.0, 120.0))
	var p: Array = pts[_rng.randi_range(0, pts.size() - 1)]
	return _layer_point(layer, Vector2(float(p[0]), float(p[1])))


## Smoke puffs: rise from a point, grow and fade
func _amb_rise(layer: Node2D, at: Texture2D, a: Dictionary) -> void:
	var spr := Sprite2D.new()
	spr.texture = at
	var sc: Array = a["scale"]
	spr.scale = Vector2.ONE * float(sc[0])
	spr.position = _pick_at(layer, a)
	spr.modulate.a = 0.0
	layer.add_child(spr)
	var life := float(a["life"])
	var tw := spr.create_tween().set_parallel(true)
	tw.tween_property(spr, "position", spr.position + Vector2(float(a["drift"]) * _rng.randf_range(0.7, 1.3), -float(a["rise"])), life).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "scale", Vector2.ONE * float(sc[1]) * _rng.randf_range(0.85, 1.15), life).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "rotation", _rng.randf_range(-0.3, 0.3), life)
	tw.tween_property(spr, "modulate:a", 0.85, life * 0.2)
	tw.tween_property(spr, "modulate:a", 0.0, life * 0.5).set_delay(life * 0.5)
	tw.chain().tween_callback(spr.queue_free)


## Lava bombs: tossed in an arc from a crater, spinning
func _amb_toss(layer: Node2D, at: Texture2D, a: Dictionary, from_point = null) -> void:
	var spr := Sprite2D.new()
	spr.texture = at
	var s := float(a["scale"])
	spr.scale = Vector2(s, s)
	var from: Vector2 = from_point if from_point != null else _pick_at(layer, a)
	var dist: Array = a["dist"]
	var dx := _rng.randf_range(float(dist[0]), float(dist[1]))
	var h := float(a["height"]) * _rng.randf_range(0.7, 1.2)
	var land := from.y + 90.0
	spr.position = from
	spr.flip_h = dx < 0.0
	layer.add_child(spr)
	var life := float(a["life"])
	var tw := spr.create_tween()
	tw.tween_method(func(u: float) -> void:
		spr.position = Vector2(from.x + dx * u, lerpf(from.y, land, u) - 4.0 * h * u * (1.0 - u))
		spr.rotation = (dx / 150.0) * u * 3.0, 0.0, 1.0, life)
	tw.parallel().tween_property(spr, "modulate:a", 0.0, life * 0.25).set_delay(life * 0.75)
	tw.tween_callback(spr.queue_free)


## Fountains: shoot up from the liquid's far edge and fall back
func _amb_spurt(layer: Node2D, at: Texture2D, a: Dictionary) -> void:
	var spr := Sprite2D.new()
	spr.texture = at
	spr.centered = false
	spr.offset = Vector2(-256.0, -512.0)
	var s := float(a["scale"]) * _rng.randf_range(0.75, 1.15)
	spr.position = Vector2(_rng.randf_range(0.0, 720.0), WATER_Y + 4.0)
	spr.scale = Vector2(s * 0.8, 0.0)
	layer.add_child(spr)
	var life := float(a["life"])
	var tw := spr.create_tween()
	tw.tween_property(spr, "scale", Vector2(s, s * 1.05), life * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "scale", Vector2(s * 0.9, s * 0.9), life * 0.25)
	tw.tween_property(spr, "scale", Vector2(s * 0.6, 0.0), life * 0.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(spr.queue_free)


## Embers and sparks: drift up in loops and fade
func _amb_drift(layer: Node2D, at: Texture2D, a: Dictionary) -> void:
	var spr := Sprite2D.new()
	spr.texture = at
	var s := float(a["scale"]) * _rng.randf_range(0.6, 1.3)
	spr.scale = Vector2(s, s)
	var from := Vector2(_rng.randf_range(0.0, 720.0), WATER_Y - _rng.randf_range(60.0, 200.0))
	spr.position = from
	spr.modulate.a = 0.0
	layer.add_child(spr)
	var life := float(a["life"]) * _rng.randf_range(0.8, 1.2)
	var rise := float(a["rise"])
	var ph := _rng.randf_range(0.0, TAU)
	var tw := spr.create_tween()
	tw.tween_method(func(u: float) -> void:
		spr.position = from + Vector2(sin(u * 6.0 + ph) * 26.0, -rise * u)
		spr.modulate.a = minf(1.0, u * 6.0) * (1.0 - smoothstep(0.6, 1.0, u)), 0.0, 1.0, life)
	tw.tween_callback(spr.queue_free)


## Snowflakes: fall slowly across the whole view, swaying
func _amb_fall(layer: Node2D, at: Texture2D, a: Dictionary) -> void:
	var spr := Sprite2D.new()
	spr.texture = at
	var sc: Array = a["scale"]
	var s := _rng.randf_range(float(sc[0]), float(sc[1]))
	spr.scale = Vector2(s, s)
	var from := Vector2(_rng.randf_range(-60.0, 780.0), WATER_Y - _rng.randf_range(900.0, 1100.0))
	spr.position = from
	spr.modulate.a = 0.0
	layer.add_child(spr)
	var life := float(a["life"]) * _rng.randf_range(0.8, 1.2)
	var ph := _rng.randf_range(0.0, TAU)
	var dist := -from.y + WATER_Y
	var tw := spr.create_tween()
	tw.tween_method(func(u: float) -> void:
		spr.position = from + Vector2(sin(u * 7.0 + ph) * 22.0 - 40.0 * u, dist * u)
		spr.rotation = sin(u * 3.0 + ph) * 0.6
		spr.modulate.a = minf(1.0, u * 8.0) * (1.0 - smoothstep(0.85, 1.0, u)), 0.0, 1.0, life)
	tw.tween_callback(spr.queue_free)


## Something passing through: a cloud, an aurora ribbon, low mist, an owl, a cart on a conveyor.
## y: height range above the liquid (world), or y_art: a line of the layer's art
func _amb_cross(layer: Node2D, at: Texture2D, a: Dictionary) -> void:
	var spr := Sprite2D.new()
	spr.texture = at
	var s := float(a["scale"]) * _rng.randf_range(0.85, 1.15)
	spr.scale = Vector2(s, s)
	var y := 0.0
	if a.has("y_art"):
		y = _layer_point(layer, Vector2(0.0, float(a["y_art"]))).y - at.get_height() * s * 0.45
	else:
		var yr: Array = a["y"]
		y = WATER_Y + _rng.randf_range(float(yr[0]), float(yr[1]))
	var ltr := _rng.randf() < 0.5
	var half := at.get_width() * s * 0.5 + 40.0
	var x0 := -half if ltr else 720.0 + half
	var x1 := 720.0 + half if ltr else -half
	spr.flip_h = not ltr
	spr.position = Vector2(x0, y)
	var alpha := float(a.get("alpha", 1.0))
	spr.modulate.a = 0.0
	layer.add_child(spr)
	var life := float(a["life"]) * _rng.randf_range(0.85, 1.15)
	var bob := float(a.get("bob", 0.0))
	var ph := _rng.randf_range(0.0, TAU)
	var tw := spr.create_tween()
	tw.tween_method(func(u: float) -> void:
		spr.position = Vector2(lerpf(x0, x1, u), y + sin(u * 14.0 + ph) * bob)
		spr.modulate.a = alpha * minf(1.0, u * 10.0) * (1.0 - smoothstep(0.9, 1.0, u)), 0.0, 1.0, life)
	tw.tween_callback(spr.queue_free)


## Little stars: pop in, twinkle and fade somewhere in the sky
func _amb_twinkle(layer: Node2D, at: Texture2D, a: Dictionary) -> void:
	var spr := Sprite2D.new()
	spr.texture = at
	var sc: Array = a["scale"]
	var s := _rng.randf_range(float(sc[0]), float(sc[1]))
	var yr: Array = a["y"]
	spr.position = Vector2(_rng.randf_range(0.0, 720.0), WATER_Y + _rng.randf_range(float(yr[0]), float(yr[1])))
	spr.scale = Vector2.ZERO
	layer.add_child(spr)
	var life := float(a["life"])
	var tw := spr.create_tween()
	tw.tween_property(spr, "scale", Vector2(s, s), life * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(spr, "rotation", _rng.randf_range(-0.6, 0.6), life)
	tw.tween_interval(life * 0.3)
	tw.tween_property(spr, "scale", Vector2.ZERO, life * 0.4).set_ease(Tween.EASE_IN)
	tw.tween_callback(spr.queue_free)


## Gears and wheels: turn in place for good, at fixed points of the layer's art
func _amb_spin(layer: Node2D, at: Texture2D, a: Dictionary) -> void:
	var k := 0
	for p in a.get("at", []):
		var spr := Sprite2D.new()
		spr.texture = at
		var s := float(a["scale"])
		spr.scale = Vector2(s, s)
		spr.position = _layer_point(layer, Vector2(float(p[0]), float(p[1])))
		layer.add_child(spr)
		var dir := 1.0 if k % 2 == 0 else -1.0
		var tw := spr.create_tween().set_loops()
		tw.tween_property(spr, "rotation", dir * TAU, TAU / maxf(0.05, float(a.get("speed", 0.5)))).as_relative()
		k += 1
