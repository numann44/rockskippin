extends SceneTree
## One gameplay clip for the store trailer: an autoplay run on one map with one throwable, recorded
## by Godot's movie writer (picture + the game's sound effects; the music bus is muted because the
## trailer lays one music track under all clips). Prints "EV <frame> <what>" lines so the trailer
## script can cut on real moments. Needs a window. Never writes the real save. Run:
##   xvfb-run -s "-screen 0 1080x1920x24" godot --path . --rendering-driver opengl3 --resolution 1080x1920 \
##     --fixed-fps 60 --write-movie /tmp/t/clip.avi --script res://tests/video_trailer_run.gd -- \
##     --autoplay --theme=1 --throwable=1 [--seed=7] [--fly-at=8] [--sink-at=30] [--max=1800]

var main: Node
var frames := 0
var seed_n := 7
var fly_at := -1
var sink_at := -1
var max_frames := 1800
var charged := false
var last_skips := -1
var was_long := false
var sink_frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_n = int(a.get_slice("=", 1))
		elif a.begins_with("--fly-at="):
			fly_at = int(a.get_slice("=", 1))
		elif a.begins_with("--sink-at="):
			sink_at = int(a.get_slice("=", 1))
		elif a.begins_with("--max="):
			max_frames = int(a.get_slice("=", 1))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.set("save_disabled", true)
	seed(seed_n)
	main.rush.rng.seed = seed_n
	main.director.rng.seed = seed_n


func _process(_delta: float) -> bool:
	frames += 1
	var mus := AudioServer.get_bus_index("Music")
	if mus >= 0:
		AudioServer.set_bus_mute(mus, true)
	var sk: int = main.skips
	if sk != last_skips:
		last_skips = sk
		print("EV %d skip %d combo %d" % [frames, sk, main.combo])
	if fly_at >= 0 and not charged and main.state == main.State.FLYING and sk >= fly_at:
		main.energy = main.ENERGY_FULL - 1
		main.combo = maxi(main.combo, 15)
		charged = true
		print("EV %d charge" % frames)
	if main.flying_long != was_long:
		was_long = main.flying_long
		print("EV %d fly %s" % [frames, str(was_long)])
	var o: Node2D = main.break_obstacle
	if is_instance_valid(o) and main.state == main.State.FLYING:
		var sp: Vector2 = main.get_viewport().get_canvas_transform() * o.position
		if sp.x > 0 and sp.x < 1080 and frames % 30 == 0:
			print("EV %d obstacle %s %s x=%d" % [frames, o.kind, o.id, int(sp.x)])
	if sink_at >= 0 and sk >= sink_at:
		main.autoplay = false
	if main.state == main.State.SINKING:
		if sink_frames == 0:
			print("EV %d sinking" % frames)
		sink_frames += 1
	if sink_frames > 90 or frames > max_frames:
		print("EV %d end" % frames)
		quit()
		return true
	return false
