extends SceneTree
## Records the seeded autoplay run of tests/feel_timing_check.gd for one throwable, as a wide
## band around the water line that follows the stone, so several throwables can be put side by
## side and their touchdowns compared (same skips, same timing). Needs a window. Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 --fixed-fps 60 --script res://tests/capture_arc_compare.gd -- --autoplay --rhythm-test \
##       --throwable=N --frames=1500 --out=/tmp/arc/N

const BAND := Vector2i(1080, 900)
var out_dir := "user://arc"
var max_frames := 1500
var main: Node
var frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--frames="):
			max_frames = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.adaptive_rng.seed = 99
	main.rush.rng.seed = 7
	main.director.rng.seed = 7
	main.fx_rng.seed = 5


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	seed(sk * 7919 + 17)
	main.autoplay_early = sk % 7 == 3 or sk % 11 == 5
	if frames > 2:
		var img := root.get_viewport().get_texture().get_image()
		var water: Vector2 = main.get_viewport().get_canvas_transform() * Vector2(main.stone.position.x, 0.0)
		var y := clampi(int(water.y) - BAND.y + 140, 0, img.get_height() - BAND.y)
		img.get_region(Rect2i(Vector2i(0, y), BAND)).save_jpg("%s/f%05d.jpg" % [out_dir, frames], 0.9)
	return frames >= max_frames or (sk > 3 and main.state != main.State.FLYING)
