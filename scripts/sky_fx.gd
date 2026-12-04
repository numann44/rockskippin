extends Node2D
## The sky's own life, in screen space behind everything (art packs 15-22, v2 skies):
## - sky_<map>_body: the one sun, moon or planet. It is very far away, so it stays put for the
##   whole run (only a hair of drift) and never repeats.
## - sky_<map>_cloud_1..3: clouds, mist or nebula wisps that drift across at different heights,
##   sizes and speeds with irregular gaps, so the sky moves like a real one without a visible loop.
## The sky picture itself stays still. Maps without these files keep just their sky picture.

const Art := preload("res://scripts/art.gd")

var cam: Camera2D
var body: Sprite2D
var clouds: Array[Texture2D] = []
var _rng := RandomNumberGenerator.new()
var _next := 0.0
var _cam0 := INF
var _drifters: Array = []
var prof: Dictionary = {}


func setup(map_id: String, camera: Camera2D, profile: Dictionary) -> void:
	cam = camera
	prof = profile
	_rng.randomize()
	var bt := Art.tex("sky_%s_body" % map_id)
	if bt:
		body = Sprite2D.new()
		body.texture = bt
		var at: Array = prof.get("sky_body_at", [0.72, 0.16])
		body.position = _size() * Vector2(float(at[0]), float(at[1]))
		body.scale = Vector2.ONE * float(prof.get("sky_body_scale", 0.6)) * _size().x / 1080.0
		add_child(body)
	for i in range(1, 4):
		var ct := Art.tex("sky_%s_cloud_%d" % [map_id, i])
		if ct:
			clouds.append(ct)
	# Start with a few clouds already in the sky, spread out
	for k in _rng.randi_range(2, 4) if not clouds.is_empty() else 0:
		_spawn(_rng.randf_range(0.0, _size().x))


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _process(delta: float) -> void:
	if cam == null:
		return
	if _cam0 == INF:
		_cam0 = cam.position.x
	var dx := cam.position.x - _cam0
	_cam0 = cam.position.x
	if body:
		# A distant body barely moves: a tiny drift over a whole run, clamped
		var at: Array = prof.get("sky_body_at", [0.72, 0.16])
		var home := _size() * Vector2(float(at[0]), float(at[1]))
		body.position.x = maxf(home.x - 90.0, body.position.x - dx * 0.002)
	if clouds.is_empty():
		return
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(3.0, 9.0)
		_spawn(_size().x + 300.0)
	for d in _drifters.duplicate():
		var s: Sprite2D = d["node"]
		# Own wind drift plus a slight parallax with the camera (nearer clouds move more)
		s.position.x -= float(d["speed"]) * delta + dx * float(d["par"])
		if s.position.x < -400.0:
			s.queue_free()
			_drifters.erase(d)


func _spawn(x: float) -> void:
	var s := Sprite2D.new()
	s.texture = clouds[_rng.randi_range(0, clouds.size() - 1)]
	var depth := _rng.randf()
	var k := lerpf(0.45, 1.0, depth) * _size().x / 1080.0
	s.scale = Vector2(k, k * _rng.randf_range(0.9, 1.1))
	s.flip_h = _rng.randf() < 0.5
	var band: Array = prof.get("sky_cloud_band", [0.05, 0.42])
	s.position = Vector2(x, _size().y * _rng.randf_range(float(band[0]), float(band[1])))
	s.modulate.a = lerpf(0.55, 0.95, depth)
	s.z_index = int(depth * 10.0)
	add_child(s)
	_drifters.append({"node": s, "speed": lerpf(5.0, 18.0, depth), "par": lerpf(0.01, 0.04, depth)})
