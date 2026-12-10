extends SceneTree
## Records an autoplay run to show how the scenery repeats: every 2nd frame at half size, plus a log
## of when each landmark (landmarks.gd) enters the screen. Needs a window (not --headless):
##   godot --path . --fixed-fps 60 --script res://tests/capture_landmarks.gd -- --autoplay --theme=1 --out=/tmp/marks --seconds=40
## With --headless it only prints the landmark log (no frames).

var out_dir := "user://marks"
var seconds := 40.0
var main: Node
var frames := 0
var shot := 0
var seen := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(7)


func _process(_delta: float) -> bool:
	if main.state != main.State.FLYING and frames == 0:
		return false
	frames += 1
	var t := frames / 60.0
	for m in main.world.get_children():
		if not (m is Parallax2D) or not m.has_method("setup"):
			continue
		for s in m.get_children():
			var spr := s as Sprite2D
			if spr == null or seen.has(spr):
				continue
			var sx: float = (spr.get_global_transform_with_canvas() * Vector2.ZERO).x
			if sx < root.get_viewport().get_visible_rect().size.x:
				seen[spr] = true
				print("t=%.1f layer=%.2f mark=%s skips=%d" % [t, m.scroll_scale.x, spr.texture.resource_path.get_file(), int(main.skips)])
	if DisplayServer.get_name() != "headless" and frames % 2 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2)
		img.save_jpg("%s/f_%05d.jpg" % [out_dir, shot], 0.8)
		shot += 1
	if t >= seconds or main.state == main.State.SINKING or main.state == main.State.RESULT:
		quit()
		return true
	return false
