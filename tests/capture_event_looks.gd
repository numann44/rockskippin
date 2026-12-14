extends SceneTree
## PREVIEW capture: one scripted run with a wind gust, a RUSH and a second gust, so the looks
## (--event-look=0 shipped, 1..3 options, scripts/event_fx.gd) can be compared. Same seed = same run.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_event_looks.gd -- --autoplay --event-look=N --theme=1 --out=/tmp/look
## Frames at half size, every other frame (30 fps).

var out_dir := "user://event_looks"
var main: Node
var frames := 0
var shot := 0
var stop_at := 34
var plan := {4: "gust", 13: "rush", 25: "gust"}
var done := {}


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
	main.events_scripted = true


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	for at in plan:
		if sk >= at and not done.has(at):
			done[at] = true
			main.force_event = plan[at]
			main.force_gust_dir = 1 if at < 10 else -1
	# One EARLY tap inside the RUSH so it runs its full length instead of escaping after 3 PERFECTs
	main.autoplay_early = main.rushing and main.rush.hops == 2
	if main.rushing and not done.has("r"):
		done["r"] = true
		print("RUSH_AT ", shot)
	if main.gust_left > 0 and not done.has("g%d" % main.gust_dir):
		done["g%d" % main.gust_dir] = true
		print("GUST_AT ", shot, " ", main.gust_dir)
	if sk >= stop_at:
		main.autoplay = false
	if frames > 6 and frames % 2 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/f%04d.jpg" % [out_dir, shot], 0.88)
		shot += 1
	return main.state == main.State.RESULT or frames > 4000
