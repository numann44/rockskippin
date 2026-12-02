extends SceneTree
## Records one throwable's feel: the wait before the throw, the throw, a few skips (PERFECT and
## a slip) and the sinking. Saves a crop around the stone every other frame plus named key frames.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_feel.gd -- --autoplay --throwable=N --out=/tmp/feel/N

const CROP := 400
var out_dir := "user://feel"
var main: Node
var frames := 0
var shot := 0
var last_skips := 0
var sink_frames := 0
var key_after: Dictionary = {}  # frame -> name
## --notap: throw, then never tap (the stone sinks on the first touchdown)
var notap := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--notap":
			notap = true
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.rush.rng.seed = 7
	main.director.rng.seed = 7


func _save(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var sp: Vector2 = main.get_viewport().get_canvas_transform() * main.stone.position
	var x := clampi(int(sp.x) - CROP / 2, 0, img.get_width() - CROP)
	var y := clampi(int(sp.y) - CROP / 2 - 60, 0, img.get_height() - CROP)
	img.get_region(Rect2i(x, y, CROP, CROP)).save_png("%s/%s.png" % [out_dir, name])


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	seed(sk * 7919 + 17)
	# PERFECTs, one slip at skip 4, then no more taps after skip 6 so it sinks
	main.autoplay_early = sk == 4
	if sk >= 6 or (notap and main.state == main.State.FLYING):
		main.autoplay = false
	if notap and main.state == main.State.FLYING and main._time_to_touchdown() < 0.12:
		_save("n%04d" % frames)
	if notap and main.state == main.State.SINKING:
		_save("n%04d" % frames)
	if frames > 8 and frames % 2 == 0 and not notap:
		_save("f%04d" % shot)
		shot += 1
	if frames == 20:
		_save("k_idle")
	if main.state == main.State.FLYING and not key_after.has("throw_done"):
		key_after["throw_done"] = true
		key_after[frames + 3] = "k_throw"
		key_after[frames + 16] = "k_throw2"
	if sk != last_skips:
		last_skips = sk
		if sk == 2:
			key_after[frames + 1] = "k_skip_perfect"
			key_after[frames + 4] = "k_skip_perfect2"
		if sk == 3:
			key_after["want_mid"] = true
		if sk == 5:
			key_after[frames + 1] = "k_skip_slip"
	if key_after.has("want_mid") and main.skips == 3 and main.hop_t >= main.hop_time * 0.5:
		key_after.erase("want_mid")
		_save("k_flight")
	if key_after.has(frames):
		_save(key_after[frames])
	if main.state == main.State.SINKING:
		sink_frames += 1
		for pair in [[4, "k_sink1"], [24, "k_sink2"], [44, "k_sink3"], [66, "k_sink4"]]:
			if sink_frames == pair[0]:
				_save(pair[1])
	return sink_frames > 80 or frames > 1500
