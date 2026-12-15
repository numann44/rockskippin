extends SceneTree
## Video of the CONTINUE? X: a run sinks, CONTINUE? comes up, the X is tapped after ~1.5 s and
## the game over card opens at once (its taps wait for the open guard). Needs a window; uses a
## throwaway save. Writes every frame as a JPG (the movie writer ignores --resolution), e.g.:
##   xvfb-run -s "-screen 0 1200x2400x24" godot --path . --resolution 1080x2340 --fixed-fps 30 \
##     --script res://tests/capture_continue_close.gd -- --out=/tmp/cont
##   ffmpeg -framerate 30 -i /tmp/cont/%04d.jpg -vf scale=540:-2 -pix_fmt yuv420p cont.mp4

var main: Node
var frames := 0
var sank_at := -1
var offer_at := -1
var out_dir := "/tmp/cont"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 1200)
	cf.set_value("gold", "coins", 4870)
	cf.set_value("diamonds", "count", 14)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "play")
	root.add_child(main)
	current_scene = main


func _tap_on(c: Control) -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = true
	t.position = c.get_global_rect().get_center()
	main.call("_unhandled_input", t)


func _process(_delta: float) -> bool:
	frames += 1
	if frames > 1:
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out_dir, frames], 0.85)
	if frames == 20:
		main.call("_throw")
	var st: int = int(main.get("state"))
	if frames > 20 and st == main.State.FLYING:
		# No taps: the stone misses its skips and goes under; a score worth a revive
		main.set("score", 820)
	if offer_at < 0 and main.get("cont_active"):
		offer_at = frames
	if offer_at > 0 and frames == offer_at + 45:
		_tap_on(main.get("cont_close"))
	if offer_at > 0 and frames == offer_at + 45 + 150:
		quit()
	if frames > 1500:
		print("TIMEOUT")
		quit(1)
	return false
