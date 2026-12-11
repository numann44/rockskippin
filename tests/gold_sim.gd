extends SceneTree
## Economy simulation for gold (scripts/gold.gd), the throwable prices (scripts/throwables.gd) and
## the map prices (scripts/themes.gd).
##
## Plays the real run rules (timing, scoring, RUSH, event director, hidden adaptive record system;
## the run code is the same as tests/adaptive_sim.gd) for three kinds of player: beginner, average
## and strong. For each it prints the typical run (skips, PERFECTs, RUSHes cleared), gold per run at
## several points of a career, and after how many runs each throwable and map can be bought when the
## player buys whatever is cheapest first (throwables and maps in one queue). The player always plays
## on the newest map bought, and NEW BEST gold is paid for that map's own record (records are per map).
##
## Run:  godot --headless --path . -s tests/gold_sim.gd -- [--players=200] [--runs=600] [--seed=1]
## It never touches the real save file.

const Main := preload("res://scripts/main.gd")
const RushScript := preload("res://scripts/rush.gd")
const Director := preload("res://scripts/director.gd")
const Skill := preload("res://scripts/skill.gd")
const Gold := preload("res://scripts/gold.gd")
const Throwables := preload("res://scripts/throwables.gd")
const Themes := preload("res://scripts/themes.gd")
const Adaptive := preload("res://scripts/adaptive.gd")

## Timing spread (ms) the player ends up with, and how they get there
const KINDS := {
	"beginner": {"sd_final": 32.0, "learning": "slow"},
	"average": {"sd_final": 22.0, "learning": "fast"},
	"strong": {"sd_final": 14.0, "learning": "plateau"},
}
const SPANS := [[0, 10], [10, 50], [50, 200], [200, 600]]

var rng := RandomNumberGenerator.new()


## Other simulations reuse this player model by extending this script (tests/stars_sim.gd)
func _is_reused() -> bool:
	return false


func _init() -> void:
	if _is_reused():
		return
	var players := 200
	var runs := 600
	var seed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed = int(a.get_slice("=", 1))
	var things := []
	for t in Throwables.all():
		things.append({"id": t["id"], "price": t["price"], "map": false})
	for t in Themes.all():
		things.append({"id": "map:" + String(t["id"]), "price": t["price"], "map": true})
	things.sort_custom(func(a, b): return int(a["price"]) < int(b["price"]))
	for kind in KINDS:
		var per_span := []
		for s in SPANS:
			per_span.append({"n": 0.0, "skips": 0.0, "perfects": 0.0, "rush": 0.0, "fly": 0.0, "best": 0.0, "gold": 0.0, "zero_p": 0.0, "golds": []})
		var unlock_at := {}
		for t in things:
			unlock_at[t["id"]] = []
		var line_gold := {}
		for i in players:
			var p := _make_player(kind, i)
			var res := _play(p, runs, seed * 100003 + i * 7919)
			var cum := 0
			var spent := 0
			var next := 0
			var cur_map := "map:lake_morning"
			var map_best := {}
			for r_i in res.size():
				var r: Dictionary = res[r_i].duplicate()
				# NEW BEST is the current map's own record
				var sc := int(r["score"])
				r["new_best"] = sc > 0 and sc > int(map_best.get(cur_map, 0))
				map_best[cur_map] = maxi(int(map_best.get(cur_map, 0)), sc)
				var lines := Gold.breakdown(r)
				var g := Gold.total(lines)
				for l in lines:
					line_gold[l["label"]] = float(line_gold.get(l["label"], 0.0)) + float(l["gold"])
				cum += g
				for si in SPANS.size():
					if r_i >= SPANS[si][0] and r_i < SPANS[si][1]:
						var acc: Dictionary = per_span[si]
						acc["n"] += 1.0
						acc["skips"] += float(r["skips"])
						acc["perfects"] += float(r["perfects"])
						acc["rush"] += float(r["rush_clears"])
						acc["fly"] += float(r["flights"])
						acc["best"] += 1.0 if r["new_best"] else 0.0
						acc["gold"] += float(g)
						acc["zero_p"] += 1.0 if int(r["perfects"]) == 0 else 0.0
						acc["golds"].append(g)
				# Buy the cheapest locked throwable as soon as it is affordable
				while next < things.size() and cum - spent >= int(things[next]["price"]):
					spent += int(things[next]["price"])
					unlock_at[things[next]["id"]].append(r_i + 1)
					if things[next]["map"]:
						cur_map = things[next]["id"]
					next += 1
			for j in range(next, things.size()):
				unlock_at[things[j]["id"]].append(runs + 1)
		print("== %s (%d players x %d runs)" % [kind, players, runs])
		for si in SPANS.size():
			var acc: Dictionary = per_span[si]
			var n: float = maxf(1.0, acc["n"])
			var gs: Array = acc["golds"]
			gs.sort()
			print("  runs %3d-%3d: skips %5.1f  PERFECT %5.1f  RUSH %.2f  FLY %.2f  new best %4.1f%%  no PERFECT %4.1f%% | gold avg %5.1f  median %d  p10 %d  p90 %d" % [
				SPANS[si][0] + 1, SPANS[si][1], acc["skips"] / n, acc["perfects"] / n, acc["rush"] / n, acc["fly"] / n, 100.0 * acc["best"] / n, 100.0 * acc["zero_p"] / n,
				acc["gold"] / n, gs[gs.size() / 2], gs[gs.size() / 10], gs[gs.size() * 9 / 10]])
		var tot := 0.0
		for k in line_gold:
			tot += float(line_gold[k])
		var shares := ""
		for k in line_gold:
			shares += "%s %d%%  " % [k, roundi(100.0 * float(line_gold[k]) / tot)]
		print("  gold share: " + shares)
		var line := "  unlock run (median, cheapest first):"
		for t in things:
			var a: Array = unlock_at[t["id"]]
			a.sort()
			var m: int = a[a.size() / 2]
			line += "  %s %d=%s" % [String(t["id"]).replace("stone_", "").replace("obj_", ""), int(t["price"]), str(m) if m <= runs else ">%d" % runs]
		print(line)
	quit()


func _make_player(kind: String, i: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind) + i
	var k: Dictionary = KINDS[kind]
	return {
		"sd_final": float(k["sd_final"]) * r.randf_range(0.9, 1.1), "bias": r.randf_range(-6.0, 6.0),
		"learning": k["learning"], "consistency": 0.12, "edge": "",
		"speed_sens": r.randf_range(0.2, 1.0), "choke": r.randf_range(1.0, 1.3),
		"weak": {"break_long": r.randf_range(1.0, 1.6), "break_quick": r.randf_range(1.0, 1.8), "tailwind": r.randf_range(1.0, 1.6), "headwind": r.randf_range(1.0, 1.4), "rush": r.randf_range(1.0, 1.3)},
	}


## One player's career: the result of every run, with whether it beat the record
func _play(p: Dictionary, runs: int, seed: int) -> Array:
	rng.seed = seed
	var ad: RefCounted = Adaptive.new()
	var now := 1.8e9
	var out := []
	for run_i in runs:
		var sd := _sd_for(p, run_i) * exp(rng.randfn(0.0, float(p["consistency"])))
		ad.begin_run(rng, now, true)
		var res := _run(p, ad, sd, true)
		now += 20.0 + float(res["skips"]) * 0.45
		var old_best := int(ad.d["best_score"])
		ad.end_run(res["score"], res["skips"], 0, res["streak"], res["cause"], now)
		res["new_best"] = int(res["score"]) > old_best and int(res["score"]) > 0
		out.append(res)
		# About 8 runs a day
		if run_i % 8 == 7:
			now += 3600.0 * 18.0
			ad.on_quit()
		else:
			now += 5.0
			ad.on_retry(now)
	return out


## Timing spread (ms) for a run, from the learning curve
func _sd_for(p: Dictionary, run_i: int) -> float:
	var fin := float(p["sd_final"])
	match p["learning"]:
		"fast":
			return fin + fin * 1.2 * exp(-run_i / 12.0)
		"slow":
			return fin + fin * 1.2 * exp(-run_i / 60.0)
		"declining":
			return fin * (1.0 + 0.4 * exp(-run_i / 15.0)) + fin * 0.003 * maxf(0.0, run_i - 60)
	return fin * (1.0 + 0.15 * exp(-run_i / 10.0))


## One run with the game's timing and scoring rules (no flights' camera, no visuals)
func _run(p: Dictionary, ad, sd_run: float, enabled: bool) -> Dictionary:
	var skips := 0
	var score := 0
	var combo := 0
	var best_combo := 0
	var near_streak := 0
	var x5_skips := 0
	var clean_start := 0
	var energy := 0
	var energy_risk := false
	var energy_saved := false
	# Same RUSH rules as the game
	var rush = RushScript.new()
	rush.rng.seed = rng.randi()
	rush.reset()
	# Same event director as the game
	var director = Director.new()
	director.rng.seed = rng.randi()
	# Onboarding runs (approximation: everything new on the first run, nothing new after it)
	director.teach = int(ad.d["total_runs"]) < Skill.TEACH_RUNS
	director.unseen = Skill.TEACH_ORDER.duplicate() if int(ad.d["total_runs"]) == 0 else []
	director.reset()
	var pending := 0
	var pattern_due := 0
	var pattern_kind := 0
	var pattern_armed := false
	var gust := 0
	var gust_kind := ""
	var win := Main.PERFECT_WINDOW
	var tc := 0
	var hop := Main.FIRST_HOP_TIME
	var base_hop := 0.82
	var event := ""
	var best := int(ad.d["best_score"])
	var perfects := 0
	var rush_clears := 0
	var flights := 0
	while true:
		var level := mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		var lv: Dictionary = ad.levers if enabled else {"window": 0.0, "near": 1.0, "speed": 1.0, "pressure": 0.0, "cue": 1.0, "rush": 0.0}
		var w := win + float(lv["window"])
		if float(lv["window"]) < 0.0:
			w = maxf(float(ad.WINDOW_FLOOR), w)
		var nw := maxf(Main.NEAR_WINDOW_MIN, Main.NEAR_WINDOW - Main.NEAR_STEP * maxi(0, level - Main.TIGHTEN_FROM + 1)) * float(lv["near"])
		var sd := sd_run * (1.0 + float(p["speed_sens"]) * clampf((0.6 - hop) / 0.3, 0.0, 1.0))
		sd *= 1.0 + 0.5 * (1.0 - float(lv["cue"]))
		if event != "":
			sd *= float(p["weak"][event])
		if best > 0 and score >= 0.8 * best and score <= best:
			sd *= float(p["choke"])
		# Concentration fades over a long run, and now and then attention lapses
		sd *= 1.0 + float(skips) / 220.0
		var e := rng.randfn(float(p["bias"]), sd) / 1000.0
		if rng.randf() < 0.0015 or skips >= 900:
			e = 0.3
		if p["edge"] == "framedrops" and rng.randf() < 0.15:
			e += rng.randf_range(-0.008, 0.008)
		var grade := 2 if absf(e) <= w else (1 if absf(e) <= nw else 0)
		ad.record_tap(e, grade, base_hop, event, score)
		if grade == 0:
			return {"score": score, "skips": skips, "streak": best_combo, "cause": "SPLASH!" if e < 0.0 else "SUNK!", "perfects": perfects, "rush_clears": rush_clears, "flights": flights, "x5_skips": x5_skips, "clean_start": clean_start}
		if grade == 1 and near_streak + 1 >= Main.HEAVY_SINK:
			return {"score": score, "skips": skips, "streak": best_combo, "cause": "TOO HEAVY!", "perfects": perfects, "rush_clears": rush_clears, "flights": flights, "x5_skips": x5_skips, "clean_start": clean_start}
		skips += 1
		var perfect := grade == 2
		if perfect and clean_start == skips - 1:
			clean_start = skips
		var clutch := false
		if perfect:
			perfects += 1
			combo += 1
			best_combo = maxi(best_combo, combo)
			clutch = near_streak >= 2
			near_streak = 0
			energy += 1
			energy_risk = false
		else:
			combo = 0
			near_streak += 1
			# Same grace as the game: one forgiven slip per bar (only puts it at risk), the next one empties it
			if energy >= Main.ENERGY_SHOW and not energy_saved:
				energy_risk = true
				energy_saved = true
			else:
				energy = 0
				energy_risk = false
				energy_saved = false
		var mult := 1
		for st in Main.MULT_STEPS:
			if combo >= int(st):
				mult += 1
		if mult == Main.MULT_STEPS.size() + 1:
			x5_skips += 1
		level = mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		var gained := 0
		var in_rush: bool = rush.active
		if perfect:
			var base := Main.POINTS_PERFECT + level - 1
			gained = (base + roundi(base * maxf(0.0, (Main.PERFECT_WINDOW - win) * 1000.0) * Main.TIGHT_BONUS_PER_MS)) * mult
			if clutch:
				gained += Main.CLUTCH_BONUS * mult
			if energy >= Main.ENERGY_FULL:
				gained += Main.flight_bonus(level, mult)
				flights += 1
				energy = 0
				energy_saved = false
			tc += 1
			if tc >= Main.PERFECT_TIGHTEN_EVERY:
				tc = 0
				win = maxf(Main.PERFECT_WINDOW_MIN, win - Main.PERFECT_TIGHTEN_STEP)
		else:
			gained = Main.POINTS_NEAR + level - 1
			tc = 0
			win += (Main.PERFECT_WINDOW - win) * 0.5
		if in_rush:
			gained *= RushScript.SCORE_MULT
		score += gained
		# Next hop
		base_hop = Main.base_hop_time(skips)
		hop = base_hop * float(Main.HEAVY_TIME[near_streak])
		event = ""
		var rr: Dictionary = rush.step(perfect, near_streak < 2, gust > 0, skips, float(lv["rush"]))
		if rr["event"] == "escaped":
			rush_clears += 1
			score += RushScript.ESCAPE_BONUS * mult
		hop *= float(rr["factor"])
		var pressure := float(lv.get("pressure", 0.0))
		var running := false
		if pending != 0:
			event = "break_long" if pending > 0 else "break_quick"
			if pattern_armed:
				pattern_armed = false
				pattern_due = skips + 1
			pending = 0
			running = true
		elif rush.busy():
			if rush.active:
				event = "rush"
			running = true
		elif gust > 0:
			gust -= 1
			event = gust_kind
			running = true
		elif pattern_due > 0 and skips >= pattern_due:
			pattern_due = 0
			if near_streak < 2:
				pending = pattern_kind
			running = pending != 0
		var busy := running or pattern_due > 0
		director.advance(skips, base_hop, busy, pressure)
		if not busy:
			var ew: Dictionary = ad.event_weights() if enabled else {"break_long": 1.0, "break_quick": 1.0, "tailwind": 1.0, "headwind": 1.0}
			var qs := Main.quick_share(Main.base_hop_time(skips + 1))
			match String(director.pick(near_streak < 2, false, qs, level, ew, pressure)):
				"long":
					pending = 1
				"quick":
					pending = -1
				"pattern":
					pending = 1
					pattern_armed = true
					pattern_kind = -1 if Main.quick_share(Main.base_hop_time(skips + 3)) > 0.1 else 1
				"gust":
					gust_kind = "tailwind" if rng.randf() < float(ew["tailwind"]) / (float(ew["tailwind"]) + float(ew["headwind"])) else "headwind"
					gust = Main.GUST_HOPS - 1
					event = gust_kind
				"rush":
					rush.request()
		if event == "break_quick":
			hop = Main.quick_hop_time(hop, base_hop)
		elif event != "" and event != "rush":
			hop *= {"break_long": Main.BREAK_LONG, "tailwind": Main.GUST_TAIL, "headwind": Main.GUST_HEAD}[event]
		elif event == "" and not busy and director.resting():
			hop *= Director.REST_SLOW
		hop *= float(lv["speed"])
		if enabled:
			ad.step(score, win)
	return {}
