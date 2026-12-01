extends SceneTree
## Records full-screen frames of LONG and QUICK obstacles for a preview video.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_obstacles.gd -- --autoplay --start=0 --plan=Q,L --out=/tmp/obs/slow
## --start=N jumps the run to skip N (tempo), --plan lists the breaks to force (Q = QUICK, L = LONG)

var out_dir := "user://obs"
var main: Node
var frames := 0
var shot := 0
var start := 0
var plan: Array = []
var started := false
var wait_skip := -1
var done_at := -1
var scale := 0.5


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--start="):
			start = int(a.get_slice("=", 1))
		elif a.begins_with("--plan="):
			plan = Array(a.get_slice("=", 1).split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(99)


func _process(_delta: float) -> bool:
	frames += 1
	if main.state == main.State.FLYING:
		if not started:
			started = true
			main.skips = start
			main.rush.gap = 9999
			wait_skip = start + 2
		main.energy = 0
		main.gust_cool = -9999
		main.break_cool = -9999
		if main.skips >= wait_skip and main.pending_break == 0 and main.rhythm_break == 0 and main.force_break == 0:
			if plan.is_empty():
				if done_at < 0:
					done_at = main.skips + 2
			else:
				main.force_break = 1 if plan.pop_front() == "L" else -1
				wait_skip = main.skips + 3
	if frames > 30:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(int(img.get_width() * scale), int(img.get_height() * scale), Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/f%05d.jpg" % [out_dir, shot], 0.9)
		shot += 1
	if (done_at >= 0 and main.skips >= done_at) or frames > 60 * 40 or main.state == main.State.RESULT:
		quit()
		return true
	return false
