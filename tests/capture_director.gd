extends SceneTree
## Records frames of an autoplay run from the throw up to --skips (default 40) for a preview video of
## the rhythm events. Long flights are kept off so the clip shows the event rhythm. A small skip counter
## is drawn in the corner (test overlay only). Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_director.gd -- --autoplay --out=/tmp/dir/after [--skips=40] [--seed=N]
## Add --teach-test to record a brand-new player's first (onboarding) run.

var out_dir := "user://director"
var main: Node
var frames := 0
var shot := 0
var max_skips := 40
var done_at := -1.0
var scale := 0.5
var counter: Label
var seed_value := 5
var last_intro := ""
var intro_until := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--skips="):
			max_skips = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed_value = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(seed_value)
	main.rush.rng.seed = seed_value
	if "director" in main:
		main.director.rng.seed = seed_value
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	counter = Label.new()
	counter.position = Vector2(36, 1780)
	counter.add_theme_font_size_override("font_size", 46)
	counter.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	counter.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	counter.add_theme_constant_override("outline_size", 10)
	layer.add_child(counter)


func _process(_delta: float) -> bool:
	frames += 1
	if main.state == main.State.FLYING:
		main.energy = 0
		counter.text = "skip %d" % main.skips
		# Onboarding runs (--teach-test): name each mechanic's first appearance for a while (test overlay only)
		if "introduced" in main.director and main.director.introduced != "" and main.director.introduced != last_intro:
			last_intro = main.director.introduced
			intro_until = frames + 150
		if frames < intro_until:
			counter.text += "   first " + last_intro.replace("_", " ").to_upper()
		if main.skips >= max_skips and done_at < 0.0:
			done_at = frames + 40
	if frames > 30:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(int(img.get_width() * scale), int(img.get_height() * scale), Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/f%05d.jpg" % [out_dir, shot], 0.85)
		shot += 1
	if (done_at >= 0.0 and frames >= done_at) or frames > 60 * 120 or main.state == main.State.RESULT:
		quit()
		return true
	return false
