extends SceneTree
## Records a whole run on one map to show its own look (art packs 15-22): the liquid, splashes,
## marks, PERFECT / EARLY / LATE, LONG and QUICK creatures, a long flight and the sinking.
## Full frames at half size, every other frame. Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_biome.gd -- --autoplay --theme=N --throwable=N --out=/tmp/biome

var out_dir := "user://biome"
var main: Node
var frames := 0
var shot := 0
var charged := false
var sink_frames := 0
var last_skips := -1
var long_shot := false
var quick_shot := false
var fly_shot := false
var pending := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(11)
	main.rush.rng.seed = 11
	main.director.rng.seed = 11


func _save(name: String, half := true) -> void:
	var img := root.get_viewport().get_texture().get_image()
	if half:
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
	img.save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	# Mostly PERFECT, an EARLY and a LATE now and then, then no more taps so it sinks
	main.autoplay_early = sk in [3, 10, 17]
	main.autoplay_late = sk in [5, 13]
	if main.state == main.State.FLYING and not charged and sk >= 19:
		main.energy = main.ENERGY_FULL - 1
		main.combo = maxi(main.combo, 15)
		charged = true
	if sk >= 26:
		main.autoplay = false
	if frames > 6 and frames % 2 == 0:
		_save("f%04d" % shot)
		shot += 1
	if sk != last_skips:
		last_skips = sk
		# Grade moments, saved a few frames after the touch. A tap planned while the count is N lands
		# on skip N + 1: 2 PERFECT, 4 EARLY, 6 LATE, 11 EARLY
		if sk in [2, 4, 6, 11]:
			pending[frames + 5] = "k_skip_%02d" % sk
			pending[frames + 11] = "k_skip_%02db" % sk
	# --grades: stop once the grade stills are taken (a short clip for the skip effect review)
	if sk >= 12 and OS.get_cmdline_user_args().has("--grades"):
		quit()
	if pending.has(frames):
		_save(pending[frames], false)
	var o: Node2D = main.break_obstacle
	if is_instance_valid(o) and main.state == main.State.FLYING:
		var sp: Vector2 = main.get_viewport().get_canvas_transform() * o.position
		if sp.x > 300 and sp.x < 800:
			if o.kind == "long" and not long_shot:
				long_shot = true
				_save("k_long_" + o.id, false)
			elif o.kind == "quick" and not quick_shot:
				quick_shot = true
				_save("k_quick_" + o.id, false)
	if main.flying_long and not fly_shot and main.hop_t > main.hop_time * 0.35:
		fly_shot = true
		_save("k_flight", false)
	if main.state == main.State.SINKING:
		sink_frames += 1
		for pair in [[6, "k_sink1"], [26, "k_sink2"], [50, "k_sink3"]]:
			if sink_frames == pair[0]:
				_save(pair[1], false)
	return sink_frames > 100 or frames > 4000
