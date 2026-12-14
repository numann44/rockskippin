extends "res://tests/gold_sim.gd"
## Whole gold economy audit: every source (run gold, album NEW finds and set bonus, map levels by
## skips, stone mastery levels, daily missions + all-3 bonus + rank, daily login) against every sink
## (throwable and map prices), for one player kind and runs per day, today's rules ("cur") or the
## proposed economy ("prop", numbers in the PROP_* constants below). Also counts diamonds (prop).
##
## Run: godot --headless --path . -s tests/economy_sim.gd -- --kind=average --rpd=10 --variant=prop
##      [--players=20] [--days=365] [--x2=0] (x2 = run-gold doubling ads a day, -1 = every run with >= 40 run gold)

const Missions := preload("res://scripts/missions.gd")
const AlbumScript := preload("res://scripts/album.gd")
const MapLevels := preload("res://scripts/map_levels.gd")
const Mastery := preload("res://scripts/mastery.gd")
const MARKS := [1, 3, 7, 14, 30, 60, 90, 120, 180, 365]

## ---- proposed economy
const PROP_PRICES := {
	"stone_pebble_small": 150, "obj_pancake": 500,
	"stone_heart": 4000, "obj_cookie": 4000, "obj_pizza_slice": 4000,
	"stone_heavy": 12000, "obj_frisbee": 12000, "obj_rubber_duck_flat": 12000, "obj_vinyl": 12000, "obj_crystal_shard": 12000,
	"obj_golden_stone": 25000,
	"tropical_beach": 150, "swamp": 1000, "frozen_lake": 3000, "candy_land": 6000,
	"chocolate_factory": 10000, "lava_volcano": 15000, "space": 22000,
}
## Run gold from score, in bands: [band top score, points per gold]
const PROP_BANDS := [[500, 8.0], [2000, 15.0], [1000000, 25.0]]
const PROP_MIN_GOLD := 2
const PROP_RANK_GOLD := 25
const PROP_ALL3_GOLD := 0
const PROP_LOGIN_GOLD := [50, 75, 0, 100, 150, 0, 0]
const PROP_LOGIN_DIA := [0, 0, 2, 0, 0, 3, 5]
const DIA := {"start": 20, "all3": 2, "rank5": 5, "legendary": 10, "set": 10, "master": 5, "star3": 5, "ad_daily": 0}

var variant := "cur"


func _is_reused() -> bool:
	return true


static func meters_for(skips: int) -> int:
	var px := Main.FIRST_HOP_DIST
	for k in range(1, skips):
		var speed := minf(Main.MAX_SPEED, Main.BASE_SPEED * (1.0 + 0.012 * k))
		px += speed * Main.base_hop_time(k)
	return int(px / Main.PX_PER_METER) if skips > 0 else 0


func _price(id: String, base: int) -> int:
	if variant == "prop":
		return int(PROP_PRICES.get(id, base))
	return base


## Run gold without NEW BEST
func _run_gold_cur(r: Dictionary) -> int:
	var g := 0
	for l in Gold.breakdown(r):
		if l["label"] != "NEW BEST":
			g += int(l["gold"])
	return g


static func prop_gold(score: int) -> int:
	var g := 0.0
	var lo := 0.0
	for b in PROP_BANDS:
		var top := float(b[0])
		if float(score) > lo:
			g += (minf(float(score), top) - lo) / float(b[1])
		lo = top
	return maxi(PROP_MIN_GOLD, roundi(g))


func _run_gold_prop(r: Dictionary) -> int:
	return prop_gold(int(r["score"]))


func _own_main() -> bool:
	return true


func _init() -> void:
	if not _own_main():
		return
	var players := 20
	var days := 365
	var kind := "average"
	var rpd := 10
	var x2 := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--days="):
			days = int(a.get_slice("=", 1))
		elif a.begins_with("--kind="):
			kind = a.get_slice("=", 1)
		elif a.begins_with("--rpd="):
			rpd = int(a.get_slice("=", 1))
		elif a.begins_with("--variant="):
			variant = a.get_slice("=", 1)
		elif a.begins_with("--x2="):
			x2 = int(a.get_slice("=", 1))
	var things := []
	for t in Throwables.all():
		things.append({"id": t["id"], "price": _price(t["id"], t["price"]), "map": false})
	for t in Themes.all():
		if int(t["price"]) > 0:
			things.append({"id": String(t["id"]), "price": _price(String(t["id"]), t["price"]), "map": true})
	things.sort_custom(func(a, b): return int(a["price"]) < int(b["price"]))
	var total_price := 0
	for t in things:
		total_price += int(t["price"])
	var SRC := ["run", "x2", "new_best", "album", "levels", "mastery", "missions", "rank", "login"]
	var unlock_day := {}
	for t in things:
		unlock_day[t["id"]] = []
	var all_day := []
	var src_at := {}
	for mk in MARKS:
		src_at[mk] = {}
		for s in SRC + ["spent", "bank", "owned", "c_album", "c_levels", "masters", "c_rank", "dia"]:
			src_at[mk][s] = []
	# score bucket -> [n, cur gold, prop gold, skips]
	var BUCKETS := [0, 100, 250, 500, 1000, 2000, 4000, 8000, 16000]
	var bk := {}
	for b in BUCKETS:
		bk[b] = [0.0, 0.0, 0.0, 0.0]
	var scores := []
	for i in players:
		var p := _make_player(kind, i)
		var res := _play(p, days * rpd, 7 * 100003 + i * 7919)
		var ms: RefCounted = Missions.new()
		ms.salt = 1 + i
		var al: RefCounted = AlbumScript.new()
		al.rng.seed = 991 + i
		var owned_thr := ["stone_classic"]
		var owned_maps := ["lake_morning"]
		var map_skips := {}
		var thr_perf := {}
		var mastery_paid := {}
		var levels := {}
		var met := {"fly": false, "rush": false}
		var src := {}
		for s in SRC:
			src[s] = 0
		var dia := DIA["start"] if variant == "prop" else 0
		var spent := 0
		var next := 0
		var done_day := -1
		var best := 0
		for d in days:
			ms.ensure_day("2027-%03d" % d, {"throwables": owned_thr, "maps": owned_maps, "met": met})
			if variant == "prop":
				src["login"] += int(PROP_LOGIN_GOLD[d % 7])
				dia += int(PROP_LOGIN_DIA[d % 7]) + int(DIA["ad_daily"])
			var x2_left := x2
			for r_i in rpd:
				var r: Dictionary = res[d * rpd + r_i]
				var thr: String = owned_thr[-1]
				var map: String = owned_maps[-1]
				for m in ms.list:
					if not bool(m["done"]):
						if String(m["thr"]) != "":
							thr = String(m["thr"])
						if String(m["map"]) != "":
							map = String(m["map"])
				var gc := _run_gold_cur(r)
				var gp := _run_gold_prop(r)
				var g := gp if variant == "prop" else gc
				src["run"] += g
				if (x2 < 0 or x2_left > 0) and g >= 40:
					x2_left -= 1
					src["x2"] += g
				var sc := int(r["score"])
				scores.append(sc)
				var bi := 0
				for b in BUCKETS:
					if sc >= b:
						bi = b
				bk[bi][0] += 1.0
				bk[bi][1] += gc
				bk[bi][2] += gp
				bk[bi][3] += float(r["skips"])
				if sc > best and sc > 0:
					src["new_best"] += Gold.NEW_BEST
					best = sc
				# album
				al.start_run(best)
				var passed := 0
				for ev in r["evs"]:
					var id: String = al.pick(map, "long" if ev[0] == "break_long" else "quick", int(ev[1]))
					if id != "" and int(r["skips"]) > int(ev[2]):
						passed += 1
						if al.passed(id, int(ev[1])) and String(AlbumScript.entry(id)["tier"]) == "legendary":
							dia += int(DIA["legendary"]) if variant == "prop" else 0
				for l in al.reward_lines():
					src["album"] += int(l["gold"])
					if l["label"] == "SET COMPLETE" and variant == "prop":
						dia += int(DIA["set"])
				al.end_run(map, sc)
				# map levels (from the most skips in one run on the map)
				var had := int(levels.get(map, 0))
				map_skips[map] = maxi(int(map_skips.get(map, 0)), int(r["skips"]))
				var now := MapLevels.level_for(map, int(map_skips[map]))
				if now > had:
					src["levels"] += MapLevels.gold_between(had, now)
					levels[map] = now
				# mastery
				thr_perf[thr] = int(thr_perf.get(thr, 0)) + int(r["perfects"])
				var lv := Mastery.level(int(thr_perf[thr]))
				if lv > int(mastery_paid.get(thr, 0)):
					src["mastery"] += Mastery.gold_between(int(mastery_paid.get(thr, 0)), lv)
					if lv >= 5 and variant == "prop":
						dia += int(DIA["master"])
					mastery_paid[thr] = lv
				# missions (collected right away)
				var stats := {"meters": meters_for(int(r["skips"])), "score": sc, "perfects": r["perfects"],
					"streak": r["streak"], "flights": r["flights"], "rush_clears": r["rush_clears"], "skips": r["skips"],
					"x5_skips": r.get("x5_skips", 0), "clean_start": r.get("clean_start", 0), "creatures": passed}
				ms.start_run(map, thr)
				ms.on_stats(stats)
				ms.end_run(stats, true)
				for k in ms.list.size():
					if ms.can_collect(k):
						var old_rank: int = ms.rank()
						var m: Dictionary = ms.list[k]
						var c: Dictionary = ms.collect(k)
						var mg := Missions.gold_of(m)
						src["missions"] += mg
						var rg := int(c["gold"]) - mg
						if variant == "prop":
							rg = PROP_RANK_GOLD * (ms.rank() - old_rank)
							for rr in range(old_rank + 1, ms.rank() + 1):
								if rr % 5 == 0:
									dia += int(DIA["rank5"])
						src["rank"] += rg
				if ms.can_collect_bonus():
					var b: int = ms.collect_bonus()
					if variant == "prop":
						src["missions"] += PROP_ALL3_GOLD
						dia += int(DIA["all3"])
					else:
						src["missions"] += b
				if int(r["flights"]) > 0:
					met["fly"] = true
				if int(r["rush_clears"]) > 0:
					met["rush"] = true
				var cum := 0
				for s in SRC:
					cum += int(src[s])
				while next < things.size() and cum - spent >= int(things[next]["price"]):
					spent += int(things[next]["price"])
					unlock_day[things[next]["id"]].append(d + 1)
					if things[next]["map"]:
						owned_maps.append(things[next]["id"])
					else:
						owned_thr.append(things[next]["id"])
					next += 1
				if next >= things.size() and done_day < 0:
					done_day = d + 1
			if (d + 1) in MARKS:
				var cum2 := 0
				for s in SRC:
					src_at[d + 1][s].append(int(src[s]))
					cum2 += int(src[s])
				src_at[d + 1]["spent"].append(spent)
				src_at[d + 1]["bank"].append(cum2 - spent)
				src_at[d + 1]["owned"].append(next)
				var fc := 0
				for e in AlbumScript.Roster.ALL:
					if al.seen.has(String(e["id"])):
						fc += 1
				src_at[d + 1]["c_album"].append(fc)
				var stc := 0
				for k in levels:
					stc += int(levels[k])
				src_at[d + 1]["c_levels"].append(stc)
				var mc := 0
				for k in mastery_paid:
					if int(mastery_paid[k]) >= 5:
						mc += 1
				src_at[d + 1]["masters"].append(mc)
				src_at[d + 1]["c_rank"].append(ms.rank())
				src_at[d + 1]["dia"].append(dia)
		for j in range(next, things.size()):
			unlock_day[things[j]["id"]].append(days + 1)
		all_day.append(done_day if done_day > 0 else days + 1)
	print("== %s, %d runs/day, variant %s, x2 %d, %d players x %d days, total price %d" % [kind, rpd, variant, x2, players, days, total_price])
	var line := "UNLOCK_DAY(median):"
	for t in things:
		line += " %s=%s" % [String(t["id"]).replace("stone_", "").replace("obj_", ""), _med(unlock_day[t["id"]], days)]
	print(line)
	print("ALL_UNLOCKED_DAY median %s  p25 %s  p75 %s" % [_med(all_day, days), _pct(all_day, 0.25, days), _pct(all_day, 0.75, days)])
	for mk in MARKS:
		if mk > days:
			continue
		var s := "DAY %3d:" % mk
		var tot := 0.0
		for k in SRC:
			var v := _mean(src_at[mk][k])
			tot += v
			s += " %s=%d" % [k, roundi(v)]
		s += " | total=%d spent=%d bank=%d owned=%.1f/19 album=%.0f/272 levels=%.1f masters=%.1f rank=%.1f dia=%d" % [roundi(tot), roundi(_mean(src_at[mk]["spent"])), roundi(_mean(src_at[mk]["bank"])), _mean(src_at[mk]["owned"]), _mean(src_at[mk]["c_album"]), _mean(src_at[mk]["c_levels"]), _mean(src_at[mk]["masters"]), _mean(src_at[mk]["c_rank"]), roundi(_mean(src_at[mk]["dia"]))]
		print(s)
	scores.sort()
	print("SCORE p10 %d p25 %d median %d p75 %d p90 %d" % [scores[scores.size() / 10], scores[scores.size() / 4], scores[scores.size() / 2], scores[scores.size() * 3 / 4], scores[scores.size() * 9 / 10]])
	for b in BUCKETS:
		var n: float = bk[b][0]
		if n > 0:
			print("BUCKET score>=%d: runs %.1f%%  skips %.0f  gold cur %.1f  prop %.1f" % [b, 100.0 * n / scores.size(), bk[b][3] / n, bk[b][1] / n, bk[b][2] / n])
	quit()


func _mean(a: Array) -> float:
	var t := 0.0
	for v in a:
		t += float(v)
	return t / maxf(1.0, a.size())


func _med(a: Array, days: int) -> String:
	return _pct(a, 0.5, days)


func _pct(a: Array, q: float, days: int) -> String:
	var b := a.duplicate()
	b.sort()
	var v: int = b[mini(b.size() - 1, int(b.size() * q))]
	return str(v) if v <= days else ">%d" % days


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
	var evs := []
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
			return {"score": score, "skips": skips, "streak": best_combo, "cause": "SPLASH!" if e < 0.0 else "SUNK!", "perfects": perfects, "rush_clears": rush_clears, "flights": flights, "x5_skips": x5_skips, "clean_start": clean_start, "evs": evs}
		if grade == 1 and near_streak + 1 >= Main.HEAVY_SINK:
			return {"score": score, "skips": skips, "streak": best_combo, "cause": "TOO HEAVY!", "perfects": perfects, "rush_clears": rush_clears, "flights": flights, "x5_skips": x5_skips, "clean_start": clean_start, "evs": evs}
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
			evs.append([event, score, skips])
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
