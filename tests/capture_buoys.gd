extends SceneTree
## Saves one in-run frame per map with a distance buoy and the BEST buoy side by side.
## Needs a window (not --headless). Run once per map:
##   godot --path . --script res://tests/capture_buoys.gd -- --autoplay --theme=3 --out=/tmp/buoys

var out_dir := "user://buoys"
var main: Node
var flying_frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(7)


func _process(_delta: float) -> bool:
	if main.state != main.State.FLYING:
		return false
	flying_frames += 1
	main.rush.gap = 9999
	main.break_cool = -9999
	main.gust_cool = -9999
	# Put the 25 m buoy left of the camera center and the BEST buoy right of it
	var b: Node2D = main.buoys
	var cx: float = main.cam.position.x
	b.start_x = cx - 25 * b.px_per_meter - 230.0
	b.record_m = 34
	b.avoid = []
	if flying_frames == 50:
		var img := root.get_viewport().get_texture().get_image()
		img.save_jpg("%s/%s.jpg" % [out_dir, String(main.theme_cfg["id"])], 0.92)
		quit()
		return true
	return false
