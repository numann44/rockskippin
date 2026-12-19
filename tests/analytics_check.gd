extends SceneTree
## Analytics events (scripts/analytics.gd): value cleaning, score bands, then the game itself with
## a throwaway save and the stub backends: a real run sends run_start and run_end with the map,
## stone and score; a rewarded ad sends ad_reward; a recorded (autoplay) run sends nothing. Run
## headless:
##   godot --headless --path . --script res://tests/analytics_check.gd

const Analytics := preload("res://scripts/analytics.gd")
const Ads := preload("res://scripts/ads.gd")

var fails := 0
var main: Node
var frames := 0
var step := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _last(event_name: String) -> Array:
	for i in range(Analytics.sent.size() - 1, -1, -1):
		if Analytics.sent[i][0] == event_name:
			return Analytics.sent[i]
	return []


func _count(event_name: String) -> int:
	var n := 0
	for e in Analytics.sent:
		if e[0] == event_name:
			n += 1
	return n


func _initialize() -> void:
	_ok(not Analytics.is_live(), "no native plugin here: stub backend")
	Analytics.log_event("x" + "y".repeat(60), {"flag": true, "n": 3, "f": 1.5, "s": "z".repeat(150)})
	var e: Array = Analytics.sent[-1]
	_ok(String(e[0]).length() == Analytics.MAX_NAME, "event name cut to 40")
	_ok(e[1]["flag"] == 1 and e[1]["n"] == 3 and is_equal_approx(e[1]["f"], 1.5), "bool to 0/1, numbers kept")
	_ok(String(e[1]["s"]).length() == Analytics.MAX_VALUE, "text cut to 100")
	_ok(Analytics.score_band(0) == "<100" and Analytics.score_band(999) == "<1000"
		and Analytics.score_band(9000) == "8000+", "score bands")
	Analytics.sent.clear()

	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	var sc := ConfigFile.new()
	sc.set_value("progress", "first_game_done", true)
	sc.set_value("record", "score", 2000)
	sc.set_value("diamonds", "started", true)
	sc.set_value("diamonds", "login_date", "2999-01-05")
	sc.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "play")
	main.set("day_override", "2999-01-05")
	root.add_child(main)
	current_scene = main


func _process(_delta: float) -> bool:
	frames += 1
	match step:
		0:
			if frames < 20:
				return false
			main.call("_reset")
			main.call("_throw")
			var s: Array = _last("run_start")
			_ok(not s.is_empty() and s[1].has("map") and s[1].has("stone"), "run_start with map and stone")
			main.set("score", 1234)
			main.call("_sink", "SPLASH!")
			step = 1
		1:
			if main.get("state") == 3:
				var r: Array = _last("run_end")
				_ok(not r.is_empty(), "run_end sent")
				if not r.is_empty():
					_ok(r[1]["score"] == 1234 and r[1]["score_band"] == "<2000", "run_end score and band")
					_ok(r[1]["new_best"] == 0 and r[1]["revived"] == 0, "run_end flags")
					_ok(r[1]["map"] == _last("run_start")[1]["map"], "same map as run_start")
				Ads.show_rewarded(self, "double_gold", func(_ok2: bool) -> void: pass)
				step = 2
				frames = 0
		2:
			if frames > 60:
				var a: Array = _last("ad_reward")
				_ok(not a.is_empty() and a[1]["placement"] == "double_gold", "ad_reward with placement")
				# A recorded run sends nothing
				var before := _count("run_start") + _count("run_end")
				main.set("autoplay", true)
				main.call("_finish_result")
				main.call("_reset")
				main.call("_throw")
				main.call("_sink", "SPLASH!")
				step = 3
				frames = 0
				set_meta("before", before)
		3:
			if main.get("state") == 3 or frames > 120:
				_ok(_count("run_start") + _count("run_end") == int(get_meta("before")), "autoplay runs send nothing")
				print("FAILS: %d" % fails)
				quit(1 if fails > 0 else 0)
	return false
