extends "res://tests/gold_sim.gd"
## Daily missions and rank calibration (scripts/missions.gd).
##
## Uses the gold simulation's players (same run rules, director, adaptive record system) and plays
## their careers as days of RUNS_PER_DAY runs, with the real mission engine: generation, fitted
## numbers, live completion, payouts, rank. The player plays the map and throwable an open mission
## asks for (every map and throwable plays the same, so only the run numbers matter), buys
## throwables and maps cheapest first, and never swaps.
##
## Prints per kind and runs per day: missions done per day, share of days with all 3 done, runs a
## mission takes, gold per day from missions + rank vs. from runs, rank after 7 / 30 / 90 days, and
## the day everything is unlocked with and without missions. Also a few example mission lists.
##
## Run:  godot --headless --path . -s tests/missions_sim.gd -- [--players=60] [--days=120] [--seed=1]

const Missions := preload("res://scripts/missions.gd")
const RUNS_PER_DAY := [3, 8, 15]


func _is_reused() -> bool:
	return true


## Distance of a run from its skips, with the game's base rhythm and speed (no rhythm breaks)
static func meters_for(skips: int) -> int:
	var px := Main.FIRST_HOP_DIST
	for k in range(1, skips):
		var speed := minf(Main.MAX_SPEED, Main.BASE_SPEED * (1.0 + 0.012 * k))
		px += speed * Main.base_hop_time(k)
	return int(px / Main.PX_PER_METER) if skips > 0 else 0


func _init() -> void:
	var players := 60
	var days := 120
	var seed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--days="):
			days = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed = int(a.get_slice("=", 1))
	var things := []
	for t in Throwables.all():
		things.append({"id": t["id"], "price": t["price"], "map": false})
	for t in Themes.all():
		things.append({"id": String(t["id"]), "price": t["price"], "map": true})
	things.sort_custom(func(a, b): return int(a["price"]) < int(b["price"]))
	var total_price := 0
	for t in things:
		total_price += int(t["price"])
	for kind in KINDS:
		for rpd in RUNS_PER_DAY:
			var runs: int = days * rpd
			var acc := {"done": 0.0, "all3": 0.0, "days": 0.0, "mgold": 0.0, "rgold": 0.0, "run_gold": 0.0}
			var rank_at := {7: [], 30: [], 90: []}
			var unlock_with := []
			var unlock_without := []
			var runs_per_mission := []
			var examples := []
			var by_tpl := {}
			var finish_runs := []
			var long_days := 0
			var long_done := 0
			var long_runs := []
			var long_dia := 0
			var scores := []
			for i in players:
				var p := _make_player(kind, i)
				var res := _play(p, runs, seed * 100003 + i * 7919)
				var ms: RefCounted = Missions.new()
				ms.salt = 1 + i
				var owned_thr := ["stone_classic"]
				var owned_maps := ["lake_morning"]
				var cum := 0
				var cum_plain := 0
				var spent := 0
				var spent_plain := 0
				var next := 0
				var next_plain := 0
				var day_with := -1
				var day_without := -1
				var met := {"fly": false, "rush": false}
				var open_since := {}
				var long_from := -1
				for d in days:
					var date := "2027-%03d" % d
					# How the day before went, per template (HARD ones apart)
					if d > 0:
						for m in ms.list:
							var key := String(m["tpl"]) + ("*" if bool(m.get("hard", false)) else "")
							var e: Array = by_tpl.get(key, [0, 0])
							e[0] += 1
							e[1] += 1 if bool(m["done"]) else 0
							by_tpl[key] = e
					ms.ensure_day(date, {"throwables": owned_thr, "maps": owned_maps, "met": met})
					for k in ms.list.size():
						open_since[k] = d * rpd
					long_from = -1
					if not ms.long.is_empty():
						long_days += 1
						long_from = d * rpd
					if i < 2 and kind == "average" and rpd == 8 and d in [0, 1, 6, 29, 89]:
						var t := []
						for m in ms.list:
							t.append(Missions.text(m))
						examples.append("day %d (rank %s): %s" % [d + 1, ms.rank_text(), " | ".join(t)])
					var done_before: int = ms.done_total
					var all_at := -1
					for r_i in rpd:
						var idx: int = d * rpd + r_i
						var r: Dictionary = res[idx]
						# Play what an open mission asks for
						var thr: String = owned_thr[-1]
						var map: String = owned_maps[-1]
						for m in ms.list:
							if not bool(m["done"]):
								if String(m["thr"]) != "":
									thr = String(m["thr"])
								if String(m["map"]) != "":
									map = String(m["map"])
						var stats := {"meters": meters_for(int(r["skips"])), "score": r["score"], "perfects": r["perfects"],
							"streak": r["streak"], "flights": r["flights"], "rush_clears": r["rush_clears"],
							"skips": r["skips"], "x5_skips": r.get("x5_skips", 0), "clean_start": r.get("clean_start", 0),
							# Creatures passed: an estimate (about one album creature every 5 skips)
							"creatures": int(r["skips"]) / 5}
						ms.start_run(map, thr)
						ms.on_stats(stats)
						var before := []
						for m in ms.list:
							before.append(bool(m["done"]))
						var lines: Array = ms.end_run(stats, true)
						scores.append(int(r["score"]))
						if all_at < 0 and ms.all_done():
							all_at = r_i + 1
						for k in ms.list.size():
							if bool(ms.list[k]["done"]) and not before[k]:
								runs_per_mission.append(idx - int(open_since[k]) + 1)
						if int(r["flights"]) > 0:
							met["fly"] = true
						if int(r["rush_clears"]) > 0:
							met["rush"] = true
						var g := Gold.total(Gold.breakdown(r))
						var mg := 0
						# The player collects every reward right after the run
						for k in ms.list.size():
							if ms.can_collect(k):
								var mission_g: int = Missions.gold_of(ms.list[k])
								var got: Dictionary = ms.collect(k)
								acc["mgold"] += float(mission_g)
								acc["rgold"] += float(int(got["gold"]) - mission_g)
								mg += int(got["gold"])
						var ld: int = ms.collect_long()
						if ld > 0:
							long_dia += ld
							long_done += 1
							long_runs.append(idx - long_from + 1)
						var bonus: int = ms.collect_bonus()
						acc["mgold"] += float(bonus)
						mg += bonus
						acc["run_gold"] += float(g)
						cum += g + mg
						cum_plain += g
						while next < things.size() and cum - spent >= int(things[next]["price"]):
							spent += int(things[next]["price"])
							if things[next]["map"]:
								owned_maps.append(things[next]["id"])
							else:
								owned_thr.append(things[next]["id"])
							next += 1
						while next_plain < things.size() and cum_plain - spent_plain >= int(things[next_plain]["price"]):
							spent_plain += int(things[next_plain]["price"])
							next_plain += 1
						if next >= things.size() and day_with < 0:
							day_with = d + 1
						if next_plain >= things.size() and day_without < 0:
							day_without = d + 1
					finish_runs.append(all_at if all_at > 0 else 999)
					acc["done"] += float(ms.done_total - done_before)
					acc["all3"] += 1.0 if ms.all_done() else 0.0
					acc["days"] += 1.0
					for dd in rank_at:
						if d + 1 == dd:
							rank_at[dd].append(ms.rank())
				unlock_with.append(day_with if day_with > 0 else days + 1)
				unlock_without.append(day_without if day_without > 0 else days + 1)
			var n: float = acc["days"]
			runs_per_mission.sort()
			unlock_with.sort()
			unlock_without.sort()
			var ranks := ""
			for dd in rank_at:
				var a: Array = rank_at[dd]
				if a.is_empty():
					continue
				a.sort()
				ranks += "  day %d: %d" % [dd, a[a.size() / 2]]
			print("== %s, %d runs/day (%d players x %d days)" % [kind, rpd, players, days])
			print("  missions done/day %.2f  all 3 done %.0f%% of days  runs per mission median %d p75 %d" % [
				acc["done"] / n, 100.0 * acc["all3"] / n, runs_per_mission[runs_per_mission.size() / 2], runs_per_mission[runs_per_mission.size() * 3 / 4]])
			print("  gold/day: runs %.0f  missions %.0f  rank %.0f  (missions+rank = +%.0f%%)" % [
				acc["run_gold"] / n, acc["mgold"] / n, acc["rgold"] / n, 100.0 * (acc["mgold"] + acc["rgold"]) / maxf(1.0, acc["run_gold"])])
			print("  rank (median)%s" % ranks)
			finish_runs.sort()
			scores.sort()
			var fr := func(q: float) -> String:
				var v: int = finish_runs[int(q * (finish_runs.size() - 1))]
				return "-" if v == 999 else str(v)
			long_runs.sort()
			print("  DIAMOND missions: %d given, %d done (%.0f%%), runs to finish median %s (p25 %s p75 %s), diamonds/day %.2f" % [long_days, long_done, 100.0 * long_done / maxf(1.0, long_days),
				str(long_runs[long_runs.size() / 2]) if long_runs.size() > 0 else "-", str(long_runs[long_runs.size() / 4]) if long_runs.size() > 0 else "-",
				str(long_runs[long_runs.size() * 3 / 4]) if long_runs.size() > 0 else "-", float(long_dia) / n])
			print("  runs to finish all 3 in a day: p25 %s median %s p75 %s   run score median %d p75 %d p90 %d" % [
				fr.call(0.25), fr.call(0.5), fr.call(0.75), scores[scores.size() / 2], scores[scores.size() * 3 / 4], scores[scores.size() * 9 / 10]])
			var uw: int = unlock_with[unlock_with.size() / 2]
			var uo: int = unlock_without[unlock_without.size() / 2]
			print("  everything unlocked (%d gold), median day: with missions %s, without %s" % [total_price,
				str(uw) if uw <= days else ">%d" % days, str(uo) if uo <= days else ">%d" % days])
			for e in examples:
				print("    " + e)
			var hard_n := 0
			var hard_done := 0
			var keys := by_tpl.keys()
			keys.sort()
			var row := ""
			for k in keys:
				var e: Array = by_tpl[k]
				if String(k).ends_with("*"):
					hard_n += e[0]
					hard_done += e[1]
				row += "  %s %d/%d" % [k, e[1], e[0]]
			print("  HARD: %d missions, %.0f%% done" % [hard_n, 100.0 * hard_done / maxf(1.0, hard_n)])
			print("  done/given per template (* = HARD):" + row)
	quit()
