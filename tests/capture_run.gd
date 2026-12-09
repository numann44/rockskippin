extends SceneTree
## Saves a few in-run frames of an autoplay run (same seed every time) to compare a run's look
## before and after a change. Needs a window (not --headless):
##   godot --path . --script res://tests/capture_run.gd -- --autoplay --theme=1 --out=/tmp/run

var out_dir := "user://run"
var main: Node
var flying_frames := 0
const SHOTS := [120, 260, 400]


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
	# Builds that still draw buoys: pretend there is a 30 m record so the BEST buoy shows too
	var b = main.get("buoys")
	if b != null:
		b.set("record_m", 30)
	if flying_frames in SHOTS:
		var img := root.get_viewport().get_texture().get_image()
		img.save_jpg("%s/%s_%d.jpg" % [out_dir, String(main.theme_cfg["id"]), flying_frames], 0.9)
	if flying_frames >= SHOTS[-1]:
		quit()
		return true
	return false
