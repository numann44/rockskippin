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
	_ok(got["gold"] == int(Missions.GOLD["general"]) + Missions.rank_gold(2) and got["rank_up"] == 2 and ms.rank() == 2, "COLLECT pays mission + rank gold %s" % str(got))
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
	# The bonus waits until the missions themselves are collected
	_ok(not ms.can_collect_bonus() and ms.to_collect() == 2, "no bonus while 2 rewards wait: %d" % ms.to_collect())
	_ok(ms.collect_bonus() == 0 and not ms.all_paid, "bonus not payable early")
	_ok(ms.history.size() == 3, "history of real runs")
	# Rewards left uncollected are paid at the next day's refresh
	var waiting: int = Missions.gold_of(ms.list[1]) + Missions.gold_of(ms.list[2]) + Missions.ALL_DONE_BONUS
	var before_total: int = ms.done_total
	ms.ensure_day("2027-03-02", ctx)
	_ok(ms.auto_granted >= waiting and ms.done_total == before_total + 2, "uncollected paid at refresh: %d" % ms.auto_granted)
	_ok(ms.to_collect() == 0, "new day starts with nothing to collect")
	# Collected singly, then the bonus: each paid once
	var cs = Missions.new()
	cs.list = [{"tpl": "g_meters", "target": 1, "thr": "", "map": "", "have": 1, "done": true, "paid": false},
		{"tpl": "t_meters", "target": 1, "thr": "stone_classic", "map": "", "have": 1, "done": true, "paid": false},
		{"tpl": "m_meters", "target": 1, "thr": "", "map": "lake_morning", "have": 1, "done": true, "paid": false}]
	var sum := 0
	for k in 3:
		_ok(not cs.can_collect_bonus(), "bonus hidden before mission %d is collected" % k)
		sum += int(cs.collect(k)["gold"])
	if Missions.ALL_DONE_BONUS > 0:
		_ok(cs.can_collect_bonus() and cs.collect_bonus() == Missions.ALL_DONE_BONUS and cs.collect_bonus() == 0, "bonus after all 3, once")
	else:
		_ok(not cs.can_collect_bonus() and cs.collect_bonus() == 0 and cs.to_collect() == 0, "no all-3 bonus")
	_ok(cs.done_total == 3 and cs.to_collect() == 0, "done_total counts each mission once")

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

	# HARD missions: about one day in 3, never the general one, run missions only, double gold,
	# a bigger number than the same mission normally asks
	var hm = Missions.new()
	hm.salt = 11
	for k in 20:
		hm.history.append({"meters": 100 + k * 30, "score": 200 + k * 50, "perfects": 10 + k, "streak": 4 + k / 2,
			"flights": k % 3, "rush_clears": k % 2, "skips": 30 + k * 3, "x5_skips": k, "clean_start": k % 7, "creatures": 2 + k / 3})
	var all_ctx := {"throwables": ["stone_classic", "obj_pancake"], "maps": ["lake_morning", "swamp"], "met": {"fly": true, "rush": true}}
	var hard_days := 0
	var seen_tpl := {}
	var prev_hard := []
	for d in 300:
		hm.ensure_day("2029-%03d" % (d + 1), all_ctx)
		var hard_here := 0
		var ids_here := []
		for i in hm.list.size():
			var m: Dictionary = hm.list[i]
			var tp := Missions.template(m)
			seen_tpl[m["tpl"]] = true
			ids_here.append(m["tpl"])
			_ok(not (m["tpl"] in prev_hard), "no repeat from yesterday (full pool): " + String(m["tpl"]))
			if bool(m.get("hard", false)):
				hard_here += 1
				_ok(i > 0, "general mission never HARD")
				_ok(String(tp["scope"]) == "run", "HARD only on run missions: " + String(m["tpl"]))
				_ok(Missions.gold_of(m) == 2 * int(Missions.GOLD[tp["slot"]]), "HARD pays double")
				_ok(int(m["target"]) > hm.target_for(tp), "HARD asks more than normal: %s %d vs %d" % [m["tpl"], m["target"], hm.target_for(tp)])
		_ok(hard_here <= 1, "at most one HARD a day")
		hard_days += hard_here
		prev_hard = ids_here
	_ok(hard_days > 60 and hard_days < 140, "HARD about one day in 3 (%d of 300)" % hard_days)
	for id in ["g_skips", "g_x5", "g_clean", "g_day_creatures", "t_streak", "t_day_runs", "m_day_skips", "m_creatures"]:
		_ok(seen_tpl.has(id), "new mission shows up: " + id)
	# "Play 3 runs with X today" counts finished runs only
	var pr = Missions.new()
	pr.list = [{"tpl": "t_day_runs", "target": 3, "thr": "obj_pancake", "map": "", "have": 0, "done": false, "paid": false}]
	for k in 3:
		pr.start_run("lake_morning", "obj_pancake")
		_ok(pr.on_stats({"meters": 10}) == 0, "no GOAL mid-run for play-runs")
		pr.end_run({"meters": 10}, true)
	_ok(bool(pr.list[0]["done"]), "3 runs with the throwable finish it")
	# x5 / creature missions wait until the player has done them a few times
	var nb = Missions.new()
	nb.salt = 5
	for d in 100:
		nb.ensure_day("2030-%03d" % (d + 1), all_ctx)
		for m in nb.list:
			_ok(not (String(m["tpl"]) in ["g_x5", "g_day_creatures", "m_creatures"]), "no x5/creature mission before seen")

	# DIAMOND mission: a one-day 4th mission about every 3-4 days (only after 5 runs), ~10 runs of
	# any play, gone at the daily reset (diamonds paid then if finished), paid once on COLLECT
	var lm = Missions.new()
	lm.salt = 9
	var lctx := {"throwables": ["stone_classic"], "maps": ["lake_morning"], "met": {"fly": false, "rush": false}}
	lm.ensure_day("2031-01-01", lctx)
	_ok(lm.long.is_empty(), "no DIAMOND mission for a brand-new player")
	for k in 6:
		lm.start_run("lake_morning", "stone_classic")
		lm.end_run({"meters": 300, "score": 500, "perfects": 20, "skips": 40, "streak": 5}, true)
	lm.ensure_day("2031-01-02", lctx)
	_ok(not lm.long.is_empty(), "DIAMOND mission comes after 5 runs")
	var lt := Missions.long_template(lm.long)
	_ok(not lt.has("needs"), "no FLY/creature DIAMOND mission before met: " + String(lm.long["tpl"]))
	var per_run := {"meters": 300, "perfects": 20, "skips": 40}
	var runs_needed := int(ceil(float(lm.long["target"]) / float(per_run[lt["stat"]])))
	_ok(runs_needed >= 12 and runs_needed <= 18, "DIAMOND mission ~14 runs: %d (%s)" % [runs_needed, Missions.long_text(lm.long)])
	lm.start_run("space", "obj_golden")
	lm.end_run({"meters": 99999, "perfects": 99999, "skips": 99999}, false)
	_ok(int(lm.long["have"]) == 0, "test runs leave the DIAMOND mission alone")
	var goals := 0
	for k in runs_needed:
		lm.start_run("lake_morning" if k % 2 else "swamp", "stone_classic")
		if k == runs_needed - 1:
			_ok(lm.on_stats(per_run) >= 1, "GOAL! live when the DIAMOND mission finishes")
		for l in lm.end_run(per_run, true):
			goals += 1 if String(l.get("text", "")) == Missions.long_text(lm.long) else 0
	_ok(bool(lm.long["done"]) and goals == 1, "DIAMOND mission done after its runs, one GOAL")
	_ok(lm.can_collect_long() and lm.to_collect() >= 1, "DIAMOND reward waits for COLLECT")
	var cf2 := ConfigFile.new()
	lm.save_to(cf2)
	var lm2 = Missions.new()
	lm2.load_from(cf2)
	_ok(str(lm2.long) == str(lm.long), "DIAMOND mission saved and loaded")
	_ok(lm.collect_long() == Missions.LONG_DIAMONDS and lm.collect_long() == 0, "DIAMOND reward paid once")
	_ok(not lm.long.is_empty() and not lm.can_collect_long(), "collected card stays (ticked) for the day")
	# Every 3-4 days, gone at the reset; finished-but-uncollected pays at the reset, unfinished pays nothing
	var starts := []
	var paid_auto := 0
	for d in 60:
		var had: bool = not lm.long.is_empty()
		var finished: bool = had and bool(lm.long["done"]) and not bool(lm.long["paid"])
		lm.ensure_day("2031-03-%02d" % (d + 1) if d < 28 else "2031-04-%02d" % (d - 27), lctx)
		if finished:
			_ok(lm.auto_dia == Missions.LONG_DIAMONDS, "finished DIAMOND mission paid at the reset")
		elif had:
			_ok(lm.auto_dia == 0, "unfinished DIAMOND mission pays nothing")
		paid_auto += lm.auto_dia
		lm.auto_dia = 0
		_ok(not (had and not lm.long.is_empty()), "never two days in a row")
		if not lm.long.is_empty():
			starts.append(d)
			# Every other one is finished and left uncollected
			if starts.size() % 2 == 0:
				lm.long["have"] = lm.long["target"]
				lm.long["done"] = true
	# Always clearly above every daily mission of the same kind that day (also after swaps)
	var big = Missions.new()
	big.salt = 21
	for k in 20:
		big.history.append({"meters": 100 + k * 30, "score": 200 + k * 50, "perfects": 10 + k, "streak": 4 + k / 2,
			"flights": 1 + k % 3, "rush_clears": k % 2, "skips": 30 + k * 3, "x5_skips": k, "clean_start": k % 7, "creatures": 2 + k / 3})
	var bctx := {"throwables": ["stone_classic", "obj_pancake"], "maps": ["lake_morning", "swamp"], "met": {"fly": true, "rush": true}}
	var checked := 0
	for d in 400:
		big.ensure_day("2032-%03d" % (d + 1), bctx)
		for sw in 2:
			if big.long.is_empty():
				break
			var st := String(Missions.long_template(big.long)["stat"])
			for m in big.list:
				if String(Missions.template(m)["stat"]) == st:
					checked += 1
					_ok(int(big.long["target"]) >= int(ceil(int(m["target"]) * 1.5)), "DIAMOND %s %d vs daily %s %d" % [big.long["tpl"], big.long["target"], m["tpl"], m["target"]])
			big.swaps_today = 0
			big.swap(2, bctx)
	_ok(checked > 10, "same-kind daily and DIAMOND seen together %d times" % checked)
	for k in range(1, starts.size()):
		var g: int = starts[k] - starts[k - 1]
		_ok(g == 3 or g == 4, "DIAMOND mission every 3-4 days: %d" % g)
	_ok(starts.size() >= 14 and paid_auto > 0, "DIAMOND days in 60: %d" % starts.size())

	print("missions_check: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
