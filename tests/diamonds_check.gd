extends SceneTree
## Diamonds, CONTINUE?, x2 and the daily login. Logic of scripts/diamonds.gd, then the game itself
## with a throwaway save: a revive offer once per run and only on a run worth it, diamonds spent
## once, the run going on after the countdown, time running out ending the run, x2 doubling the
## SCORE gold once and counting the day's uses. Run headless:
##   godot --headless --path . --script res://tests/diamonds_check.gd

const Diamonds := preload("res://scripts/diamonds.gd")

var fails := 0
var main: Node
var frames := 0
var step := 0
var t_mark := 0
var gold_before := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	# --- logic
	var d = Diamonds.new()
	d.ensure_start()
	d.ensure_start()
	_ok(d.count == Diamonds.START, "start diamonds once")
	var got := []
	for day in ["2027-01-01", "2027-01-02", "2027-01-05", "2027-01-06", "2027-01-07", "2027-01-08", "2027-01-09", "2027-01-10"]:
		got.append(d.claim_login(day))
		_ok(d.claim_login(day).is_empty(), "one claim per day (%s)" % day)
	_ok(int(got[0].get("gold", 0)) == 100 and int(got[1].get("dia", 0)) == 2 and int(got[2].get("gold", 0)) == 200, "cycle order, a missed day does not reset")
	_ok(int(got[6].get("dia", 0)) == 10 and int(got[5].get("gold", 0)) == 500 and int(got[7].get("gold", 0)) == 100, "day 7 then back to day 1")
	_ok(d.count == Diamonds.START + 2 + 5 + 10, "login diamonds counted: %d" % d.count)
	_ok(Diamonds.for_rank(5) == Diamonds.RANK and Diamonds.for_rank(10) == Diamonds.RANK and Diamonds.for_rank(4) == 0, "rank diamonds every 5th")
	_ok(not Diamonds.revive_ok(0, 0) and Diamonds.revive_ok(1, 0) and Diamonds.revive_ok(5, 2000), "revive offered on every run that scored")
	_ok(d.can_x2("2027-02-01", 1) and not d.can_x2("2027-02-01", 0), "x2 on every run with gold")
	for i in 10:
		d.use_x2("2027-02-01")
	_ok(d.can_x2("2027-02-01", 100) and d.x2_used == 10, "x2 has no daily cap")
	var cf := ConfigFile.new()
	d.save_to(cf)
	var e = Diamonds.new()
	e.load_from(cf)
	_ok(e.count == d.count and e.login_step == d.login_step and e.x2_used == 10 and e.started, "save and load")

	# --- the game
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	var sc := ConfigFile.new()
	sc.set_value("progress", "first_game_done", true)
	sc.set_value("record", "score", 2000)
	sc.set_value("diamonds", "count", 25)
	sc.set_value("diamonds", "started", true)
	sc.set_value("diamonds", "login_date", "2999-01-01")
	sc.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "play")
	main.set("day_override", "2999-01-01")
	root.add_child(main)
	current_scene = main


func _process(_delta: float) -> bool:
	frames += 1
	match step:
		0:
			if frames < 20:
				return false
			main.call("_throw")
			main.set("score", 1500)
			main.call("_sink", "SPLASH!")
			step = 1
		1:
			if main.get("cont_active"):
				_ok(true, "CONTINUE? offered on a run worth it")
				main.call("_continue_with", "dia")
				_ok(int(main.get("dia").count) == 15, "10 diamonds spent: %d" % main.get("dia").count)
				_ok(main.get("revived") and main.get("counting"), "revived, countdown runs")
				step = 2
				t_mark = frames
			elif frames > 400:
				_ok(false, "CONTINUE? offered")
				step = 9
		2:
			if not main.get("paused"):
				_ok(main.get("state") == 1 and int(main.get("score")) == 1500, "run goes on with its score")
				main.call("_sink", "SPLASH!")
				step = 3
				t_mark = frames
			elif frames - t_mark > 600:
				_ok(false, "countdown ends")
				step = 9
		3:
			if main.get("state") == 3:
				_ok(not main.get("cont_active"), "second sink: no offer, the run ends")
				main.call("_finish_result")
				gold_before = int(main.get("gold"))
				step = 4
			elif main.get("cont_active"):
				_ok(false, "second sink offered again")
				step = 9
		4:
			var sg: int = main.get("result_score_gold")
			_ok(main.get("x2_btn").visible == (sg >= 1), "x2 shown on every run with SCORE gold (%d)" % sg)
			main.call("_use_x2")
			step = 5
			t_mark = frames
		5:
			if frames - t_mark > 60:
				var sg: int = main.get("result_score_gold")
				_ok(int(main.get("gold")) == gold_before + sg, "x2 adds the SCORE gold once: %d -> %d" % [gold_before, main.get("gold")])
				_ok(int(main.get("dia").x2_used) == 1 and not main.get("x2_btn").visible, "one use counted, button gone")
				main.call("_use_x2")
				_ok(int(main.get("gold")) == gold_before + sg, "no second x2 on the same card")
				# Time running out ends the run
				main.call("_reset")
				main.call("_throw")
				main.set("score", 1500)
				main.call("_sink", "SPLASH!")
				step = 6
				t_mark = frames
		6:
			if main.get("state") == 3:
				_ok(int(main.get("dia").count) == 15, "timed out: no diamonds spent")
				# Revive by ad, with the game covered by the ad (focus lost) until it closes
				main.call("_reset")
				main.call("_throw")
				main.set("score", 50)
				main.call("_sink", "SPLASH!")
				step = 10
				t_mark = frames
			elif frames - t_mark > 1200:
				_ok(false, "time out ends the run")
				step = 9
		10:
			if main.get("cont_active"):
				_ok(true, "CONTINUE? offered on a short run too")
				main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				main.call("_continue_with", "ad")
				_ok(main.get("revive_ad_busy"), "ad on screen")
				step = 11
				t_mark = frames
			elif frames - t_mark > 400:
				_ok(false, "CONTINUE? offered on a short run")
				step = 9
		11:
			if frames - t_mark == 600:
				_ok(main.get("state") == 2 and not main.get("cont_active") and not main.get("revived"), "while the ad covers the game: no new offer, no game over, no revive yet")
				main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
				step = 12
				t_mark = frames
		12:
			if main.get("counting"):
				_ok(main.get("revived") and frames - t_mark >= 10, "back in front: revive, then the 3-2-1 (after %d frames)" % (frames - t_mark))
				step = 13
				t_mark = frames
			elif frames - t_mark > 200:
				_ok(false, "revive after the ad")
				step = 9
		13:
			if not main.get("paused"):
				_ok(main.get("state") == 1 and frames - t_mark >= 120, "countdown ran in full (%d frames)" % (frames - t_mark))
				main.call("_reset")
				main.get("dia").login_date = "2998-12-31"
				main.call("_show_screen", "menu")
				step = 7
				t_mark = frames
			elif frames - t_mark > 600:
				_ok(false, "countdown ends after the ad revive")
				step = 9
		7:
			if frames - t_mark == 10:
				_ok(main.get("login_open"), "gift opens on the day's first menu visit")
				main.call("_snooze_login")
			elif frames - t_mark == 40:
				_ok(not main.get("login_open"), "X closes the gift")
				_ok(main.get("dia").can_claim_login("2999-01-01"), "X keeps today's gift claimable")
				if main.get("missions_root").visible:
					main.call("_show_screen", "menu")
				_ok(not main.get("login_open"), "not again on the same menu stay")
				main.call("_show_screen", "play")
				main.call("_show_screen", "menu")
			elif frames - t_mark == 60:
				_ok(main.get("login_open"), "gift back after a run")
				var c0: int = main.get("dia").count
				var g0: int = main.get("gold")
				main.call("_claim_login")
				_ok(not main.get("dia").can_claim_login("2999-01-01") and (main.get("dia").count > c0 or int(main.get("gold")) > g0), "COLLECT pays after a snooze")
				step = 9
		9:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			print("diamonds_check: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
			quit(1 if fails > 0 else 0)
			return true
	return false
