extends SceneTree
## Checks the creature album (scripts/album.gd, scripts/album_roster.gd):
## - every map has 20 Common, 8 Rare, 4 Epic and 2 Legendary creatures, half LONG and half QUICK in
##   every tier, and no id appears twice;
## - a pick only ever returns a creature of the asked map and kind whose art is in the game, and
##   never a tier before its score opens it;
## - picking draws only from the album's own random stream, never from the global one the game's
##   rhythm events use;
## - found / SEEN / set bonus bookkeeping.
## Presentation only, end to end: run tests/feel_timing_check.gd twice, with and without --no-album,
## and diff the outputs: hop times, distances, speeds and scores must match (only the drawn arc
## height may differ, as it already does between maps, because the arc clears the creature's art).
## Run:  godot --headless --path . --script res://tests/album_check.gd

const Album := preload("res://scripts/album.gd")
const Roster := preload("res://scripts/album_roster.gd")
const Themes := preload("res://scripts/themes.gd")

var fails := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	var ids := {}
	for e in Roster.ALL:
		_check(not ids.has(e["id"]), "duplicate id " + String(e["id"]))
		ids[e["id"]] = true
	var want := {"common": 20, "rare": 8, "epic": 4, "legendary": 2}
	var with_art := 0
	for t in Themes.all():
		var m := String(t["id"])
		for tier in want:
			var all := Album.of_map(m, "", tier)
			_check(all.size() == want[tier], "%s %s: %d creatures" % [m, tier, all.size()])
			_check(Album.of_map(m, "long", tier).size() == want[tier] / 2, "%s %s: LONG/QUICK split" % [m, tier])
		for e in Album.of_map(m):
			if Album.has_art(String(e["id"])):
				with_art += 1
	print("roster: %d creatures, %d with art in the game" % [Roster.ALL.size(), with_art])

	# Picks: right map and kind, art present, tier open
	var a := Album.new()
	a.rng.seed = 3
	seed(12345)
	var before := randi()
	seed(12345)
	var tiers_seen := {}
	for run in 300:
		a.start_run()
		for s in [0, 100, 300, 500, 900, 1400, 2500]:
			for kind in ["long", "quick"]:
				for t in Themes.all():
					var m := String(t["id"])
					var id := a.pick(m, kind, s)
					if id == "":
						continue
					var e := Album.entry(id)
					_check(e["map"] == m and e["kind"] == kind, "pick %s for %s %s" % [id, m, kind])
					_check(Album.has_art(id), "pick without art: " + id)
					if not a.seen.has(id) and e["tier"] != "common":
						_check(float(s) >= float(a.opens[e["tier"]]), "new %s before it opened (score %d)" % [e["tier"], s])
						_check(Album.of_map(m).filter(func(x): return a.seen.has(String(x["id"]))).size() >= int(Album.GATE[e["tier"]]), "new %s before its gate" % e["tier"])
					tiers_seen[e["tier"]] = true
					if run % 3 == 0:
						a.passed(id, s)
	_check(randi() == before, "album picks touched the global random stream")
	print("tiers picked: ", tiers_seen.keys())

	# Discovery pace: never more than the per-run allowance of new creatures on a map
	var c := Album.new()
	c.rng.seed = 7
	var most := 0
	var dry := 0
	var longest_dry := 0
	for run in 200:
		c.start_run()
		var news := 0
		var commons_left := not c._with_art("space", "long", "common", false).is_empty() \
			or not c._with_art("space", "quick", "common", false).is_empty()
		for s in range(0, 3000, 150):
			for kind in ["long", "quick"]:
				var id := c.pick("space", kind, s)
				if id != "" and c.passed(id, s):
					news += 1
		if run > 0:
			most = maxi(most, news)
		dry = 0 if news > 0 or not commons_left else dry + 1
		longest_dry = maxi(longest_dry, dry)
	_check(most <= Album.NEW_COMMON + 2, "at most %d new per run after the first (got %d)" % [Album.NEW_COMMON + 2, most])
	_check(longest_dry < Album.COMMON_GAP + 4, "a new Common at least every %d runs (longest wait %d)" % [Album.COMMON_GAP + 4, longest_dry])
	print("longest wait for a new Common: ", longest_dry, " runs")
	print("most new in one run: ", most, ", space found after 200 long runs: ", c.found_count("space"))

	# Variety: with 8 creatures of a kind found, a run deals all 8 before any comes back
	var v := Album.new()
	v.rng.seed = 11
	var longs := Album.of_map("lake_morning", "long", "common")
	for k in 8:
		v.seen[String(longs[k]["id"])] = 1
	for e in Album.of_map("lake_morning", "quick", "common"):
		v.seen[String(e["id"])] = 1
	var worst_gap := 99
	for run in 30:
		v.start_run()
		v.budget["lake_morning"] = {"common": 0, "special": 0, "rolled": {}, "bonus": true, "per_kind": {}}
		var got := []
		for i in 8:
			got.append(v.pick("lake_morning", "long", 50 + i * 40))
		var uniq := {}
		for id in got:
			uniq[id] = true
		worst_gap = mini(worst_gap, uniq.size())
	_check(worst_gap == 8, "8 LONG picks in a run show 8 different creatures (worst %d)" % worst_gap)
	print("variety: 8 LONG picks over 8 found -> ", worst_gap, " different at worst")

	# First run on a map: 4 finds, 2 LONG + 2 QUICK
	var f := Album.new()
	f.rng.seed = 5
	f.start_run()
	var kinds := {"long": 0, "quick": 0}
	for i in 12:
		for kind in ["long", "quick"]:
			var id := f.pick("swamp", kind, 20 + i * 30)
			if id != "" and f.passed(id, 20 + i * 30):
				kinds[kind] += 1
	_check(kinds["long"] == 2 and kinds["quick"] == 2, "first run: 2 LONG + 2 QUICK finds (got %s)" % str(kinds))

	# A run past the shared BEST (or far past the usual score) earns one more new Common
	var g := Album.new()
	g.rng.seed = 9
	for e in Album.of_map("swamp", "", "common").slice(0, 4):
		g.seen[String(e["id"])] = 1
	for sc in [200, 220, 240]:
		g.end_run("swamp", sc)
	g.start_run(900)
	g.budget["swamp"] = {"common": 0, "special": 0, "rolled": {}, "bonus": false, "per_kind": {}}
	g.pick("swamp", "long", 300)
	_check(int(g.budget["swamp"]["common"]) == 0, "no bonus below 1.5x usual and BEST")
	g.pick("swamp", "long", 340)
	_check(int(g.budget["swamp"]["common"]) == 1 or g.run_found.size() > 0 or bool(g.budget["swamp"]["bonus"]), "bonus past 1.5x usual")
	var bonus_before := bool(g.budget["swamp"]["bonus"])
	g.pick("swamp", "long", 950)
	_check(bonus_before and int(g.budget["swamp"]["common"]) <= 1, "at most one bonus a run")

	# Bookkeeping
	var b := Album.new()
	b.start_run()
	var first: Dictionary = Album.of_map("lake_morning")[0]
	_check(b.passed(String(first["id"]), 42), "first pass is a new find")
	_check(not b.passed(String(first["id"]), 99), "second pass is not new")
	_check(int(b.seen[first["id"]]) == 2 and int(b.first[first["id"]]) == 42, "SEEN count and first score")
	var lines := b.reward_lines()
	_check(lines.size() == 1 and int(lines[0]["gold"]) == Album.GOLD[first["tier"]], "gold line for one find")
	for e in Album.of_map("lake_morning"):
		b.passed(String(e["id"]), 10)
	_check(b.sets_done.has("lake_morning"), "set complete")
	var total := 0
	for l in b.reward_lines():
		total += int(l["gold"])
	var expect := Album.SET_GOLD
	for e in Album.of_map("lake_morning"):
		expect += int(Album.GOLD[e["tier"]])
	_check(total == expect, "set gold %d (expected %d)" % [total, expect])

	print("album check: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
