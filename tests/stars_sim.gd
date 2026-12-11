extends "res://tests/gold_sim.gd"
## Map stars calibration (scripts/stars.gd).
##
## Uses the gold simulation's players (same run rules, director, adaptive record system) for a whole
## career, buying throwables and maps cheapest first. Every map plays the same, so what changes from
## map to map is how far into their career a player is when they get there. For each map it prints:
## - the run scores of players right after they unlock it (median, p75, p90 of the best of their
##   first N runs on it), to pick thresholds from
## - for the skip goals in scripts/stars.gd: the share of players who earn each star within 3, 10,
##   30, 100 and 300 runs on that map, and the median number of runs it takes
##
## The player is assumed to keep playing a map once they have it (runs after the unlock count for it).
## Star gold is added to the economy, so the unlock runs printed include it.
##
## Run:  godot --headless --path . -s tests/stars_sim.gd -- [--players=150] [--runs=900] [--seed=1] [--dump=scores.json]

const Stars := preload("res://scripts/stars.gd")
const WINDOWS := [3, 10, 30, 100, 300]


func _is_reused() -> bool:
	return true


func _init() -> void:
	var players := 150
	var runs := 900
	var seed := 1
	var dump := ""
	var dumped := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dump="):
			dump = a.get_slice("=", 1)
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed = int(a.get_slice("=", 1))
	var things := []
	for t in Throwables.all():
		things.append({"id": t["id"], "price": t["price"], "map": ""})
	for t in Themes.all():
		things.append({"id": "map:" + String(t["id"]), "price": t["price"], "map": String(t["id"])})
	things.sort_custom(func(a, b): return int(a["price"]) < int(b["price"]))
	var maps: Array = Themes.all()
	for kind in KINDS:
		# per map: list of per-player arrays of scores after unlocking
		var after := {}
		var after_skips := {}
		var unlock_runs := {}
		var star_gold_tot := 0.0
		var all_gold := 0.0
		for m in maps:
			after[m["id"]] = []
			after_skips[m["id"]] = []
			unlock_runs[m["id"]] = []
		for i in players:
			var p := _make_player(kind, i)
			var res := _play(p, runs, seed * 100003 + i * 7919)
			var unlocked := {"lake_morning": 0}
			var stars := {}
			var cum := 0
			var spent := 0
			var next := 0
			var cur := "lake_morning"
			var map_best := {}
			var map_sk := {}
			for r_i in res.size():
				var r: Dictionary = res[r_i].duplicate()
				var sc := int(r["score"])
				r["new_best"] = sc > 0 and sc > int(map_best.get(cur, 0))
				map_best[cur] = maxi(int(map_best.get(cur, 0)), sc)
				var g := Gold.total(Gold.breakdown(r))
				# Stars on the map being played
				var have := int(stars.get(cur, 0))
				map_sk[cur] = int(map_sk.get(cur, 0)) + int(r["skips"])
				var now := Stars.earned(cur, int(map_sk[cur]))
				if now > have:
					var sg := Stars.gold_for(cur, have, now)
					g += sg
					star_gold_tot += sg
					stars[cur] = now
				cum += g
				all_gold += g
				while next < things.size() and cum - spent >= int(things[next]["price"]):
					spent += int(things[next]["price"])
					if things[next]["map"] != "":
						cur = things[next]["map"]
						unlocked[cur] = r_i + 1
					next += 1
			for m in maps:
				var mid: String = m["id"]
				if unlocked.has(mid):
					unlock_runs[mid].append(int(unlocked[mid]))
					var s := []
					for r_i in range(int(unlocked[mid]), res.size()):
						s.append(int(res[r_i]["score"]))
					after[mid].append(s)
					var sk := []
					for r_i in range(int(unlocked[mid]), res.size()):
						sk.append(int(res[r_i]["skips"]))
					after_skips[mid].append(sk)
				else:
					after[mid].append([])
					after_skips[mid].append([])
		dumped[kind] = {"score": after, "skips": after_skips, "unlock": unlock_runs}
		print("== %s (%d players x %d runs), star gold = %.0f%% of all gold" % [kind, players, runs, 100.0 * star_gold_tot / maxf(1.0, all_gold)])
		for m in maps:
			var mid: String = m["id"]
			var ur: Array = unlock_runs[mid]
			ur.sort()
			var got := ur.size()
			var line := "  %-17s reached by %3d%%  at run %s" % [mid, roundi(100.0 * got / players), str(ur[got / 2]) if got > 0 else "-"]
			# best of first N runs on the map
			var bests := ""
			for n in WINDOWS:
				var b := []
				for s in after[mid]:
					if (s as Array).size() >= n:
						var mx := 0
						for k in n:
							mx = maxi(mx, int(s[k]))
						b.append(mx)
				b.sort()
				if b.size() > 0:
					bests += "  best%d %d/%d/%d" % [n, b[b.size() / 2], b[b.size() * 3 / 4], b[b.size() * 9 / 10]]
			print(line + bests)
			var th: Array = Stars.thresholds(mid)
			for si in th.size():
				var t := int(th[si])
				var sl := "      star %d @ %5d:" % [si + 1, t]
				var need := []
				for s in after_skips[mid]:
					var k := -1
					var tot_sk := 0
					for j in (s as Array).size():
						tot_sk += int(s[j])
						if tot_sk >= t:
							k = j + 1
							break
					need.append(k)
				for n in WINDOWS:
					var c := 0
					var tot := 0
					for k in need:
						if got > 0:
							pass
					for idx in need.size():
						if (after[mid][idx] as Array).size() >= n or (int(need[idx]) > 0 and int(need[idx]) <= n):
							tot += 1
							if int(need[idx]) > 0 and int(need[idx]) <= n:
								c += 1
					sl += "  in%d %3d%%" % [n, roundi(100.0 * c / maxf(1.0, tot))] if tot > 0 else "  in%d   - " % n
				var ok := []
				for k in need:
					if int(k) > 0:
						ok.append(int(k))
				ok.sort()
				sl += "  | earned by %3d%% of those there, median %s runs" % [roundi(100.0 * ok.size() / maxf(1.0, got)), str(ok[ok.size() / 2]) if ok.size() > 0 else "-"]
				print(sl)
	# --dump=file.json: every player's run scores after each map's unlock, per player type, for tuning
	if dump != "":
		var f := FileAccess.open(dump, FileAccess.WRITE)
		f.store_string(JSON.stringify(dumped))
	quit()
