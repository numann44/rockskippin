extends SceneTree
## Logic checks for daily missions and rank (scripts/missions.gd), no window needed:
## - a new day builds 3 missions (one per slot); the same day keeps them; the next day replaces them
## - the auto-open rule: opens once per day until closed, again the next day
## - missions only ask for owned throwables and maps, and FLY/RUSH ones only once met
## - no template repeats from the day before, no stat twice in one day
## - swap prices 0, 20, 40, 80, 80 and the counter resets the next day; done missions cannot be swapped
## - live GOAL count, end-of-run payout lines, the all-3 bonus once, rank ups
## - test runs (keep = false) change nothing
## - save and load keep everything
##   godot --headless --path . -s tests/missions_check.gd

const Missions := preload("res://scripts/missions.gd")

var fails := 0


func _ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	var ctx := {"throwables": ["stone_classic", "obj_pancake"], "maps": ["lake_morning", "swamp"], "met": {"fly": false, "rush": false}}
	var ms = Missions.new()
	ms.salt = 7
	_ok(ms.ensure_day("2027-01-01", ctx), "first day builds missions")
	_ok(ms.list.size() == 3, "3 missions")
	_ok(not ms.ensure_day("2027-01-01", ctx), "same day keeps them")
	# Auto-open
	_ok(ms.should_auto_open("2027-01-01"), "auto-opens on a new day")
	ms.mark_auto_opened("2027-01-01")
	_ok(not ms.should_auto_open("2027-01-01"), "not again the same day after closing")
	_ok(ms.should_auto_open("2027-01-02"), "auto-opens again the next day")

	# Many days: ownership, mechanics, no repeats, distinct stats
	var prev := []
	for d in 200:
		var date := "2027-%03d" % (d + 10)
		ms.ensure_day(date, ctx)
		var ids := []
		var stats := []
		for m in ms.list:
			var t := Missions.template(m)
			ids.append(m["tpl"])
			stats.append(t["stat"])
			_ok(String(t.get("needs", "")) == "", "no FLY/RUSH mission before met: " + String(m["tpl"]))
			if t["slot"] == "throwable":
				_ok(m["thr"] in ctx["throwables"], "owned throwable")
			if t["slot"] == "map":
				_ok(m["map"] in ctx["maps"], "owned map")
			_ok(not (m["tpl"] in prev), "no repeat from yesterday: " + String(m["tpl"]))
		_ok(stats[0] != stats[1] and stats[1] != stats[2] and stats[0] != stats[2], "distinct stats in a day %s" % str(stats))
		_ok([Missions.template(ms.list[0])["slot"], Missions.template(ms.list[1])["slot"], Missions.template(ms.list[2])["slot"]] == ["general", "throwable", "map"], "slot order")
		prev = ids
	# Met mechanics can show up
	ctx["met"] = {"fly": true, "rush": true}
	var seen_need := false
	for d in 200:
		ms.ensure_day("2028-%03d" % d, ctx)
		for m in ms.list:
			if String(Missions.template(m).get("needs", "")) != "":
				seen_need = true
	_ok(seen_need, "FLY/RUSH missions appear once met")

	# Same date + salt gives the same missions
	var a = Missions.new()
	a.salt = 99
	var b = Missions.new()
	b.salt = 99
	a.ensure_day("2027-05-05", ctx)
	b.ensure_day("2027-05-05", ctx)
	_ok(str(a.list) == str(b.list), "deterministic per date and salt")

	# Swap prices
	ms = Missions.new()
	ms.salt = 3
	ms.ensure_day("2027-02-01", ctx)
	var prices := []
	for k in 5:
		prices.append(ms.swap_price())
		_ok(ms.swap(1, ctx), "swap %d works" % k)
	_ok(prices == [0, 20, 40, 80, 80], "swap prices %s" % str(prices))
	ms.list[0]["done"] = true
	_ok(not ms.can_swap(0), "done mission cannot be swapped")
	ms.ensure_day("2027-02-02", ctx)
	_ok(ms.swap_price() == 0, "free swap again the next day")

	# Runs: live GOAL, payouts, all-3 bonus once, rank up
	ms = Missions.new()
	ms.salt = 5
	ms.ensure_day("2027-03-01", ctx)
	ms.done_total = 2
	ms.list = [
		{"tpl": "g_meters", "target": 300, "thr": "", "map": "", "have": 0, "done": false, "paid": false},
		{"tpl": "t_perfects", "target": 20, "thr": "obj_pancake", "map": "", "have": 0, "done": false, "paid": false},
		{"tpl": "m_day_meters", "target": 500, "thr": "", "map": "swamp", "have": 0, "done": false, "paid": false},
	]
	var run := {"meters": 320, "score": 500, "perfects": 25, "streak": 10, "flights": 0, "rush_clears": 0}
	# Wrong throwable and map: only the general one counts
	ms.start_run("lake_morning", "stone_classic")
	_ok(ms.on_stats(run) == 1, "live GOAL for the general one only")
	_ok(ms.on_stats(run) == 0, "GOAL said once")
	var lines: Array = ms.end_run(run, true)
	_ok(lines.size() == 1 and lines[0]["label"] == "GOAL" and lines[0]["gold"] == 0, "GOAL line without gold %s" % str(lines))
	_ok(ms.can_collect(0) and ms.to_collect() == 1 and ms.rank() == 1, "reward waits for COLLECT, rank not yet")
	var got: Dictionary = ms.collect(0)
	_ok(got["gold"] == 30 + Missions.rank_gold(2) and got["rank_up"] == 2 and ms.rank() == 2, "COLLECT pays mission + rank gold %s" % str(got))
	_ok(not ms.can_collect(0) and int(ms.collect(0)["gold"]) == 0, "collected once")
	# Test run changes nothing
	ms.start_run("swamp", "obj_pancake")
	_ok(ms.end_run(run, false).is_empty() and not ms.list[1]["done"], "test run keeps nothing")
	# Day mission adds up over runs
	ms.start_run("swamp", "obj_pancake")
	lines = ms.end_run(run, true)
	_ok(ms.list[1]["done"] and not ms.list[2]["done"] and int(ms.list[2]["have"]) == 320, "day mission sums: %s" % str(ms.list[2]))
	ms.start_run("swamp", "stone_classic")
	_ok(ms.on_stats({"meters": 200}) == 1, "day mission finishes live with the sum")
	lines = ms.end_run({"meters": 200}, true)
	_ok(ms.can_collect_bonus() and ms.to_collect() == 3, "bonus collectable with 2 rewards waiting: %d" % ms.to_collect())
	_ok(ms.collect_bonus() == Missions.ALL_DONE_BONUS and ms.collect_bonus() == 0, "bonus collected once")
	_ok(ms.history.size() == 3, "history of real runs")
	# Rewards left uncollected are paid at the next day's refresh
	var waiting: int = Missions.gold_of(ms.list[1]) + Missions.gold_of(ms.list[2])
	var before_total: int = ms.done_total
	ms.ensure_day("2027-03-02", ctx)
	_ok(ms.auto_granted >= waiting and ms.done_total == before_total + 2, "uncollected paid at refresh: %d" % ms.auto_granted)
	_ok(ms.to_collect() == 0, "new day starts with nothing to collect")

	# Save and load
	var cf := ConfigFile.new()
	ms.save_to(cf)
	var c = Missions.new()
	c.load_from(cf)
	_ok(str(c.list) == str(ms.list) and c.done_total == ms.done_total and c.day == ms.day and c.salt == ms.salt and c.all_paid == ms.all_paid, "save/load")

	# Fitted numbers: from a player's history, clamped and rounded
	var f = Missions.new()
	for k in 20:
		f.history.append({"meters": 100 + k * 30, "score": 0, "perfects": 0, "streak": 0, "flights": 0, "rush_clears": 0})
	var t := Missions.template({"tpl": "g_meters"})
	var n: int = f.target_for(t)
	_ok(n % 50 == 0 and n >= 450 and n <= 600, "fitted meters %d" % n)

	# A brand-new player (only the starting stone and Lake): never anything locked, swaps too
	var fresh := {"throwables": ["stone_classic"], "maps": ["lake_morning"], "met": {"fly": false, "rush": false}}
	var nw = Missions.new()
	nw.salt = 3
	for d in 120:
		nw.ensure_day("2028-%03d" % (d + 1), fresh)
		nw.swaps_today = 0
		for k in 3:
			nw.swap(1, fresh)
			nw.swap(2, fresh)
		for m in nw.list:
			_ok(String(m["thr"]) in ["", "stone_classic"], "new player: only the starting stone, got " + String(m["thr"]))
			_ok(String(m["map"]) in ["", "lake_morning"], "new player: only Lake, got " + String(m["map"]))
	# An old save holding a mission for something not owned is rebuilt on the same day
	nw.list[1]["thr"] = "obj_golden"
	nw.list[1]["done"] = false
	nw.list[2]["map"] = "space"
	nw.list[2]["done"] = false
	nw.ensure_day(nw.day, fresh)
	_ok(String(nw.list[1]["thr"]) == "stone_classic" and String(nw.list[2]["map"]) == "lake_morning", "locked missions from an old save are rebuilt")
	_ok(Missions.template(nw.list[1])["slot"] == "throwable" and Missions.template(nw.list[2])["slot"] == "map", "rebuilt in the same slot")

	print("missions_check: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
