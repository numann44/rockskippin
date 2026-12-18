extends SceneTree
## A video of a revive: a run played with PERFECT taps, a miss, CONTINUE?, the ad choice (the ad
## itself is the stub, with the game losing and getting back focus around it), the 3-2-1, the run
## going on at its tempo, a second miss (no second offer) and the game over card with x2.
## Prints the hop time before the sink and after the revive. Needs a window; never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --fixed-fps 30 --write-movie /tmp/v/revive.avi --script res://tests/video_revive.gd

var main: Node
var frames := 0
var phase := 0
var mark := 0
var tapping := false
var skips_at_sink := 0
var printed := false
const FIRST_SKIPS := 30
const AFTER_SKIPS := 8


func _initialize() -> void:
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 4870)
	cf.set_value("diamonds", "count", 14)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 2)
	cf.set_value("diamonds", "login_date", "2999-01-01")
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	main.set("day_override", "2999-01-01")
	root.add_child(main)
	current_scene = main


func _tap_if_due(delta: float) -> void:
	if not tapping or main.get("paused") or main.get("state") != 1 or int(main.get("pending")) != 0:
		return
	if float(main.call("_time_to_touchdown")) <= delta * 0.5:
		main.call("_on_tap", false)


func _process(delta: float) -> bool:
	frames += 1
	_tap_if_due(delta)
	match phase:
		0:
			if frames == 40:
				main.call("_show_screen", "play")
			elif frames == 60:
				main.call("_throw")
				tapping = true
				phase = 1
		1:
			if int(main.get("skips")) >= FIRST_SKIPS:
				print("before the miss: skips %d, hop time %.3f s, speed %.0f" % [main.get("skips"), main.get("hop_time"), main.get("hop_speed")])
				tapping = false
				phase = 2
		2:
			if main.get("cont_active"):
				skips_at_sink = int(main.get("skips"))
				phase = 3
				mark = frames
		3:
			if frames - mark == 45:
				main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				main.call("_continue_with", "ad")
			elif frames - mark == 75:
				main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
				phase = 4
		4:
			if main.get("state") == 1 and not main.get("paused"):
				print("after the revive: skips %d, first hop time %.3f s, speed %.0f" % [main.get("skips"), main.get("hop_time"), main.get("hop_speed")])
				tapping = true
				phase = 5
		5:
			if int(main.get("skips")) == skips_at_sink + 1 and not printed:
				print("second hop after the revive: hop time %.3f s" % main.get("hop_time"))
				printed = true
			if int(main.get("skips")) >= skips_at_sink + AFTER_SKIPS:
				tapping = false
				phase = 6
		6:
			if main.get("state") == 3:
				phase = 7
				mark = frames
		7:
			if frames - mark == 75:
				main.call("_finish_result")
			elif frames - mark == 150:
				for f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]:
					DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
				quit()
				return true
	if frames > 30 * 120:
		print("video_revive: timed out in phase %d" % phase)
		quit(1)
		return true
	return false
