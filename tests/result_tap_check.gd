extends SceneTree
## Game over taps: a tap while the gold count-up runs only fast-forwards it (rows, total and
## coins land at once), a second tap right after is held off by a short guard, and only a tap
## on the settled card closes it. Gold is in the save before any tap. Run headless:
##   godot --headless --path . --script res://tests/result_tap_check.gd

var main: Node
var frames := 0
var fails := 0
var t0 := 0.0


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "play")
	root.add_child(main)
	current_scene = main


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _tap() -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = true
	t.position = Vector2(540, 300)
	main.call("_unhandled_input", t)


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _saved_gold() -> int:
	var cf := ConfigFile.new()
	cf.load("user://save.cfg")
	return int(cf.get_value("gold", "coins", -1))


func _state() -> int:
	return int(main.get("state"))


func _process(_delta: float) -> bool:
	frames += 1
	var RESULT: int = main.State.RESULT
	match frames:
		30:
			main.set("best_score", 9999)
			main.set("skips", 34)
			main.set("perfects", 20)
			main.set("rush_clears", 1)
			main.set("score", 214)
			main.call("_show_result")
			t0 = _now()
			_check(_saved_gold() == int(main.get("result_earned")) and _saved_gold() > 0, "gold saved as soon as the card opens (%d)" % _saved_gold())
			# A tap carried over from the run: ignored
			_tap()
			_check(_state() == RESULT and not main.get("result_settled"), "tap in the first 0.6 s is ignored")
	if frames > 30 and _now() - t0 >= 0.65 and t0 > 0.0:
		t0 = -1.0
		_check(not main.get("result_settled"), "still counting at 0.65 s")
		_tap()
		_check(_state() == RESULT, "first tap does not close the card")
		_check(main.get("result_settled"), "first tap fast-forwards to the end")
		var all_rows := true
		for l in main.get("result_lines").get_children():
			all_rows = all_rows and l.modulate.a == 1.0
		_check(all_rows, "all gold rows visible")
		_check(main.get("result_total_label").text == "+%d" % main.get("result_earned"), "total shows its final value")
		_check(main.get("result_score").text == "214", "score shows its final value")
		# A fast double tap: held off by the guard
		_tap()
		_check(_state() == RESULT, "an instant second tap is held off")
		t0 = -_now()
	if t0 < -1.0 and _now() + t0 >= 0.3:
		_check(main.get("gold_label").text == str(main.get("gold")), "counter reached the new gold (%s)" % main.get("gold_label").text)
		_tap()
		_check(_state() != RESULT, "tap on the settled card closes it")
		print("DONE fails=%d" % fails)
		quit(1 if fails > 0 else 0)
	if frames > 2000:
		print("TIMEOUT")
		quit(1)
	return false
