extends SceneTree
## Screenshots of the first-launch flow and the menu guide, from a fresh (throwaway) save:
## TAP TO START -> the first run starts at once (TAP! on the slowed landings) -> its result (no RETRY)
## -> the menu with guide stage 1, then stages 2 and 3 (as after runs 2 and 3), then a later launch
## that opens on the menu. Needs a window (not --headless). Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --resolution 1080x2340 \
##     --script res://tests/capture_first_launch.gd -- --out=/tmp/shots

var out_dir := "user://shots"
var main: Node
var t := 0.0
var step := 0
var wait := 1.2
var shot_n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	_launch()


func _launch() -> void:
	if main:
		main.queue_free()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("screen", "title")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func _shot(name: String) -> void:
	shot_n += 1
	root.get_texture().get_image().save_jpg("%s/%02d-%s.jpg" % [out_dir, shot_n, name], 0.88)
	print("saved ", name)


func _tap(pos := Vector2(540, 1500)) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = true
	ev.position = pos
	main.call("_unhandled_input", ev)


func _process(delta: float) -> bool:
	t += delta / maxf(Engine.time_scale, 0.05)
	if t < wait:
		return false
	t = 0.0
	wait = 1.0
	match step:
		0:
			_shot("title")
			_tap()
			wait = 0.05
		1:
			# Wait for the first slowed landing and its TAP! cue
			if not main.call("_assist_active") or main.call("_time_to_touchdown") > 0.2:
				t = wait
				return false
			wait = 0.12
		2:
			_shot("first_run_tap_cue")
			wait = 0.05
		3:
			# No taps: the stone sinks and the result comes
			if int(main.get("state")) != 3:
				t = wait
				return false
			wait = 3.2
		4:
			_shot("first_result")
			_tap()
			wait = 0.6
		5:
			_tap()
			wait = 1.6
		6, 7, 8:
			_shot("menu_guide_1_%d" % (step - 5))
			_tap()
			wait = 1.0
		9:
			_shot("menu_after_guide_1")
			main.get("progress").totals["runs"] = 2
			main.call("_show_screen", "menu")
			wait = 1.6
		10, 11:
			_shot("menu_guide_2_%d" % (step - 9))
			_tap()
			wait = 1.0
		12:
			main.get("progress").totals["runs"] = 3
			main.call("_show_screen", "menu")
			wait = 1.6
		13, 14:
			_shot("menu_guide_3_%d" % (step - 12))
			_tap()
			wait = 1.0
		15:
			main.call("_save")
			_launch()
			wait = 1.5
		16:
			_shot("later_launch")
			return true
	step += 1
	return false
