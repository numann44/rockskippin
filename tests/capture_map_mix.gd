extends SceneTree
## Records a short run on one map to show its own mix of events (scripts/map_mix.gd): mostly PERFECT
## with a few EARLY/LATE taps, then the taps stop, the stone sinks and the game over card shows the
## map's gold line. Frames at half size, every other frame (30 fps at --fixed-fps 60).
## Needs a window (not --headless). Never keeps gold (autoplay runs are test runs). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_map_mix.gd -- --autoplay --theme=N --out=/tmp/mix [--skips=45]
## (--theme is 1-based in display order: 1 lake ... 8 space)

var out_dir := "user://map_mix"
var main: Node
var frames := 0
var shot := 0
var stop_at := 45
var over_frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--skips="):
			stop_at = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(7)
	main.rush.rng.seed = 7
	main.director.rng.seed = 7


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	main.autoplay_early = sk in [4, 23]
	main.autoplay_late = sk in [37]
	if sk >= stop_at:
		main.autoplay = false
	if frames > 6 and frames % 2 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/f%04d.jpg" % [out_dir, shot], 0.88)
		shot += 1
	if main.state == main.State.RESULT:
		over_frames += 1
	return over_frames > 200 or frames > 6000
