extends SceneTree
## Records frames of QUICK obstacles on one map and logs when each one reacts, for preview stills.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_quick.gd -- --theme=1 --autoplay --out=/tmp/q/1
## Frames go to <out>/f00000.jpg...; <out>/log.txt lists "frame id" for every QUICK reaction.

var out_dir := "user://quick"
var main: Node
var frames := 0
var shot := 0
var started := false
var wait_skip := -1
var breaks_left := 5
var done_at := -1
var log_lines: PackedStringArray = []
var watched: Node2D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--breaks="):
			breaks_left = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(7)


func _on_reacted(o: Node2D) -> void:
	log_lines.append("%d %s" % [shot, o.id])


func _process(_delta: float) -> bool:
	frames += 1
	if main.state == main.State.FLYING:
		if not started:
			started = true
			main.director.off = true
			wait_skip = main.skips + 2
		main.energy = 0
		if is_instance_valid(main.break_obstacle) and main.break_obstacle != watched:
			watched = main.break_obstacle
			watched.reacted.connect(_on_reacted)
		if main.skips >= wait_skip and main.pending_break == 0 and main.rhythm_break == 0 and main.force_break == 0:
			if breaks_left <= 0:
				if done_at < 0:
					done_at = main.skips + 2
			else:
				breaks_left -= 1
				main.force_break = -1
				wait_skip = main.skips + 3
	if frames > 30:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/f%05d.jpg" % [out_dir, shot], 0.85)
		shot += 1
	if (done_at >= 0 and main.skips >= done_at) or frames > 60 * 45 or main.state == main.State.RESULT:
		var f := FileAccess.open(out_dir + "/log.txt", FileAccess.WRITE)
		f.store_string("\n".join(log_lines) + "\n")
		f.close()
		quit()
		return true
	return false
