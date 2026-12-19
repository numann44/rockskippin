extends SceneTree
## After a revive the run must go on at the tempo it had: past the one slow opening hop, every
## skip's base hop time (the rhythm; the speed follows the same skip count) is the same as in a run that never died, skip for skip.
## Plays a control run with PERFECT taps to skip SINK_AT + AFTER, then a run that sinks at SINK_AT,
## is revived with diamonds and goes on to the same skip. Throwaway save; never the real one.
##   godot --headless --path . --fixed-fps 60 --script res://tests/revive_tempo_check.gd

var main: Node
var frames := 0
var phase := 0
var fails := 0
var tapping := false
var last_skips := -1
var control := {}
var revived_run := {}
var rec := control
const SINK_AT := 40
const AFTER := 25


func _initialize() -> void:
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 100)
	cf.set_value("diamonds", "count", 50)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_date", "2999-01-01")
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	main.set("day_override", "2999-01-01")
	root.add_child(main)
	current_scene = main


func _ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _tap_if_due(delta: float) -> void:
	if not tapping or main.get("paused") or main.get("state") != 1 or int(main.get("pending")) != 0:
		return
	if float(main.call("_time_to_touchdown")) <= delta * 0.5:
		main.call("_on_tap", false)


func _record() -> void:
	var s: int = main.get("skips")
	if s != last_skips and main.get("state") == 1:
		last_skips = s
		rec[s] = [float(main.get("cur_base_hop")), float(main.get("skips"))]


func _process(delta: float) -> bool:
	frames += 1
	_tap_if_due(delta)
	_record()
	match phase:
		0:
			if frames == 20:
				main.call("_show_screen", "play")
				main.call("_throw")
				tapping = true
				phase = 1
		1:
			if int(main.get("skips")) >= SINK_AT + AFTER:
				tapping = false
				phase = 2
		2:
			if main.get("state") == 3:
				main.call("_finish_result")
				main.call("_reset")
				main.call("_show_screen", "play")
				rec = revived_run
				last_skips = -1
				main.call("_throw")
				tapping = true
				phase = 3
		3:
			if int(main.get("skips")) >= SINK_AT:
				tapping = false
				phase = 4
		4:
			if main.get("cont_active"):
				main.call("_continue_with", "dia")
				phase = 5
		5:
			if main.get("state") == 1 and not main.get("paused"):
				_ok(float(main.get("hop_time")) >= 1.0, "one slow opening hop after the revive (%.2f s)" % main.get("hop_time"))
				tapping = true
				phase = 6
		6:
			if int(main.get("skips")) >= SINK_AT + AFTER:
				var n := 0
				var bad := 0
				for s in revived_run:
					if s <= SINK_AT or not control.has(s):
						continue
					n += 1
					var a: Array = control[s]
					var b: Array = revived_run[s]
					if absf(a[0] - b[0]) > 0.0005:
						bad += 1
						print("  skip %d: control %.3f s, revived %.3f s" % [s, a[0], b[0]])
				_ok(n >= AFTER - 2 and bad == 0, "tempo after the revive = the run that never died, skip for skip (%d skips compared)" % n)
				if control.has(SINK_AT + 1):
					print("  skip %d tempo: %.3f s per hop (start of a run: %.3f s)" % [SINK_AT + 1, control[SINK_AT + 1][0], control.get(1, [0.0])[0]])
				phase = 9
		9:
			for f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
			print("revive_tempo_check: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
			quit(1 if fails > 0 else 0)
			return true
	if frames > 60 * 400:
		_ok(false, "finished in time (phase %d)" % phase)
		phase = 9
	return false
