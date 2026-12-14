extends SceneTree
## Checks the creature album (scripts/album.gd, scripts/album_roster.gd):
## - every map has 20 Common, 8 Rare, 4 Epic and 2 Legendary creatures, half LONG and half QUICK in
##   every tier, and no id appears twice;
## - a pick only ever returns a creature of the asked map and kind whose art is in the game;
## - new slots: the first run on a map brings 1 LONG + 1 QUICK Common, later runs at most 3 new,
##   spaced at least SLOT_GAP obstacles apart, at most one Rare/Epic/Legendary, never a long wait;
## - picking draws only from the album's own random stream, never from the global one the game's
##   rhythm events use;
## - found / SEEN bookkeeping; each rarity's reward waits to be collected, once.
## Presentation only, end to end: run tests/feel_timing_check.gd twice, with and without --no-album,
## and diff the outputs: hop times, distances, speeds and scores must match (only the drawn arc
## height may differ, as it already does between maps, because the arc clears the creature's art).
## Run:  godot --headless --path . --script res://tests/album_check.gd

const Album := preload("res://scripts/album.gd")
const Roster := preload("res://scripts/album_roster.gd")
const Themes := preload("res://scripts/themes.gd")
const Gold := preload("res://scripts/gold.gd")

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
					tiers_seen[e["tier"]] = true
					if run % 3 == 0:
						a.passed(id, s)
	_check(randi() == before, "album picks touched the global random stream")
	print("tiers picked: ", tiers_seen.keys())

	# Discovery pace: at most 3 new per later run, spaced, one rarer find at most, no long wait
	var c := Album.new()
	c.rng.seed = 7
	var most := 0
	var dry := 0
	var longest_dry := 0
	var close := 0
	var two_special := 0
	var counts := [0, 0, 0, 0]
	for run in 300:
		c.start_run()
		var news := 0
		var specials := 0
		var last_at := -99
		var at := 0
		for s in range(0, 3000, 150):
			for kind in ["long", "quick"]:
				var id := c.pick("space", kind, s)
				if id != "" and c.passed(id, s):
					news += 1
					# (a fresh map's very first finds may sit close: a kind with nobody found has to show someone new)
					if run > 0 and at - last_at < Album.SLOT_GAP:
						close += 1
					last_at = at
					if Album.entry(id)["tier"] != "common":
						specials += 1
				at += 1
		if run > 0:
			most = maxi(most, news)
			counts[mini(news, 3)] += 1
		if specials > 1:
			two_special += 1
		# Once the Commons are all found, only the rare tiers' odds are left: long waits are normal then
		var commons_left := c.found_count("space") < Album.of_map("space").size() and \
			not (c._with_art("space", "long", "common", false).is_empty() and c._with_art("space", "quick", "common", false).is_empty())
		dry = 0 if news > 0 or not commons_left else dry + 1
		longest_dry = maxi(longest_dry, dry)
	_check(most <= 3, "at most 3 new per run after the first (got %d)" % most)
	_check(close == 0, "new ones at least %d obstacles apart (%d too close)" % [Album.SLOT_GAP, close])
	_check(two_special == 0, "at most one Rare/Epic/Legendary per run (%d runs with more)" % two_special)
	_check(longest_dry <= Album.DRY_RUNS + 1, "a new one at least every %d runs (longest wait %d)" % [Album.DRY_RUNS + 1, longest_dry])
	print("new per run 0/1/2/3: ", counts, ", longest wait ", longest_dry, ", space found after 300 long runs: ", c.found_count("space"))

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
		v.budget["lake_morning"] = {"slots": 0, "special": false, "n": 0, "last_new": -99, "per_kind": {}}
		var got := []
		for i in 8:
			got.append(v.pick("lake_morning", "long", 50 + i * 40))
		var uniq := {}
		for id in got:
			uniq[id] = true
		worst_gap = mini(worst_gap, uniq.size())
	_check(worst_gap == 8, "8 LONG picks in a run show 8 different creatures (worst %d)" % worst_gap)
	print("variety: 8 LONG picks over 8 found -> ", worst_gap, " different at worst")

	# First run on a map: 2 Common finds, 1 LONG + 1 QUICK
	var f := Album.new()
	f.rng.seed = 5
	f.start_run()
	var kinds := {"long": 0, "quick": 0}
	for i in 12:
		for kind in ["long", "quick"]:
			var id := f.pick("swamp", kind, 20 + i * 30)
			if id != "" and f.passed(id, 20 + i * 30):
				kinds[kind] += 1
				_check(Album.entry(id)["tier"] == "common", "first run finds are Common")
	_check(kinds["long"] == 1 and kinds["quick"] == 1, "first run: 1 LONG + 1 QUICK find (got %s)" % str(kinds))

	# Rarer odds grow with the run's distance and stay small
	var o := Album.new()
	for t in ["rare", "epic", "legendary"]:
		_check(o.tier_odds("lava_volcano", t, 50) < o.tier_odds("lava_volcano", t, 2000), "%s odds grow with distance" % t)
	_check(o.tier_odds("lava_volcano", "legendary", 9999) < 0.002, "Legendary odds per slot stay tiny without pity")

	# Bookkeeping
	var b := Album.new()
	b.start_run()
	var first: Dictionary = Album.of_map("lake_morning")[0]
	_check(b.passed(String(first["id"]), 42), "first pass is a new find")
	_check(not b.passed(String(first["id"]), 99), "second pass is not new")
	_check(int(b.seen[first["id"]]) == 2 and int(b.first[first["id"]]) == 42, "SEEN count and first score")
	var lines := b.reward_lines()
	_check(lines.size() == 1 and Gold.total(lines) == Album.GOLD[first["tier"]], "gold line for one find")
	_check(not b.can_collect_tier("lake_morning", "common") and int(b.collect_tier("lake_morning", "common")["gold"]) == 0, "no rarity gold before the rarity is complete")
	for e in Album.of_map("lake_morning", "", "common"):
		b.passed(String(e["id"]), 10)
	_check(b.can_collect_tier("lake_morning", "common") and not b.can_collect_tier("lake_morning", "rare") and b.set_waiting(), "Common reward waits once all Commons are found")
	var rc: Dictionary = b.collect_tier("lake_morning", "common")
	_check(int(rc["gold"]) == Album.TIER_GOLD["common"] and int(rc["diamonds"]) == 0 and not b.can_collect_map("lake_morning"), "Common reward paid, map not done")
	_check(int(b.collect_tier("lake_morning", "common")["gold"]) == 0 and not b.set_waiting(), "Common reward only once")
	for e in Album.of_map("lake_morning"):
		b.passed(String(e["id"]), 10)
	_check(b.sets_done.has("lake_morning"), "set complete")
	var expect := 0
	for e in Album.of_map("lake_morning"):
		expect += int(Album.GOLD[e["tier"]])
	_check(Gold.total(b.reward_lines()) == expect, "finds pay %d at game over, the set itself nothing (got %d)" % [expect, Gold.total(b.reward_lines())])
	var paid := 0
	var dias := 0
	for t in ["rare", "epic", "legendary"]:
		var r: Dictionary = b.collect_tier("lake_morning", t)
		paid += int(r["gold"])
		dias += int(r["diamonds"])
	_check(paid == int(Album.TIER_GOLD["rare"]) + int(Album.TIER_GOLD["epic"]) + int(Album.TIER_GOLD["legendary"]), "rarity rewards paid (%d)" % paid)
	_check(dias == 0, "rarity rewards pay no diamonds (%d)" % dias)
	_check(Album.MAP_GOLD == 1500 and Album.MAP_DIAMONDS == 20, "whole map 1500 gold + 20 diamonds")
	_check(b.set_waiting() and b.can_collect_map("lake_morning"), "the whole map's reward waits")
	var rm: Dictionary = b.collect_map("lake_morning")
	_check(int(rm["gold"]) == Album.MAP_GOLD and int(rm["diamonds"]) == Album.MAP_DIAMONDS and b.sets_paid.has("lake_morning"), "whole map pays gold and diamonds")
	_check(int(b.collect_map("lake_morning")["gold"]) == 0, "whole map reward only once")
	_check(not b.set_waiting(), "nothing waits after all collected")
	var o2 := Album.new()
	o2.sets_done["swamp"] = true
	o2.sets_paid["swamp"] = true
	for e in Album.of_map("swamp"):
		o2.seen[String(e["id"])] = 1
	_check(not o2.can_collect_tier("swamp", "common") and not o2.can_collect_map("swamp"), "a map paid the old way pays nothing again")
	var cf := ConfigFile.new()
	b.save_to(cf)
	var b2 := Album.new()
	b2.load_from(cf)
	_check(not b2.can_collect_tier("lake_morning", "rare") and b2.tier_paid("lake_morning", "common") and b2.sets_done.has("lake_morning"), "collected rewards saved")

	print("album check: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
