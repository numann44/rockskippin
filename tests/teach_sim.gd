extends SceneTree
## Simulation for onboarding, variety and the skill profile (scripts/director.gd + scripts/skill.gd).
##
## Plays simulated players run after run with the game's timing rules, event director, RUSH and skill
## profile, once with the current director and once with the 0.1.12 one (tests/baseline/director_0_1_12.gd,
## no onboarding, no skill profile), and prints a table per player type:
##   novice, average, strong, and "wind weak" (fine everywhere but in gusts).
## Rows: old = 0.1.12 as shipped (half budget for a new player's first 3 runs), norm = 0.1.12 without that
## (today's game once you are past the first runs), new = the current director.
## Players learn a little every run, and the first few hops of a mechanic they have never met are
## harder (SURPRISE), which is what onboarding is for.
##
## Run: godot --headless --path . -s tests/teach_sim.gd -- [--players=300] [--runs=30] [--seed=1]
##
## Columns:
##   all seen r1/r2/r3 = share of players who have met every mechanic (LONG, QUICK, wind, SPEED UP,
##                       pattern, RUSH) by the end of run 1 / 2 / 3
##   skips r1-3, r4+   = mean skips per run in the first three runs / later runs
##   ev/40             = events started per 40 skips (runs 4+, skips 1-60)
##   types/run         = distinct event types in the first 60 skips of runs that got that far
##   surprise          = share of runs that ended within 2 hops of a mechanic's very first appearance
##   peak10            = 90th percentile of the most events started in any 10 skips of a run
##   wind share        = share of events that were gusts; wind deaths = runs ended in a gust (per 100 runs)

const Main := preload("res://scripts/main.gd")
const RushScript := preload("res://scripts/rush.gd")
const Director := preload("res://scripts/director.gd")
const OldDirector := preload("res://tests/baseline/director_0_1_12.gd")
const Skill := preload("res://scripts/skill.gd")

const PROFILES := {
	"novice": {"sd": 31.0, "learn": 0.45, "weak": {}},
	"average": {"sd": 24.0, "learn": 0.35, "weak": {}},
	"strong": {"sd": 15.0, "learn": 0.25, "weak": {}},
	"wind weak": {"sd": 22.0, "learn": 0.35, "weak": {"tailwind": 1.9, "headwind": 1.9}},
	"long weak": {"sd": 22.0, "learn": 0.35, "weak": {"long": 1.9}},
	## Extreme: weak at LONG and wind, strong at QUICK, and the record system leaning hard toward QUICK
	## (its worst case: x7.5 for QUICK) every run
	"extreme": {"sd": 20.0, "learn": 0.35, "weak": {"long": 2.0, "tailwind": 1.8, "headwind": 1.8, "quick": 0.8},
			"w": {"break_long": 1.0, "break_quick": 7.5}},
}
## Event kinds counted for the mix table
const KINDS := ["long", "quick", "gust", "pattern", "rush"]
## Everyone finds events a bit harder than plain skips (timing spread multiplier)
const EVENT_SD := {"long": 1.15, "quick": 1.25, "tailwind": 1.1, "headwind": 1.1, "rush": 1.2, "pattern": 1.1, "speed_up": 1.05}
## The first hops of a never-met mechanic
const SURPRISE := 1.45
const SURPRISE_HOPS := 2

var rng := RandomNumberGenerator.new()
var mix_rows: Array = []
## --trace prints the first-time timeline of the first players of each type (new director)
var trace := false
var line := ""
## "norm" rows: the 0.1.12 director without its new-player half budget (today's game for everyone else)
var plain_old := false


func _init() -> void:
	var players := 300
	var runs := 30
	var seed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a == "--trace":
			trace = true
		elif a.begins_with("--seed="):
			seed = int(a.get_slice("=", 1))
	print("%-10s %-4s | %-16s | %-6s %-5s | %-5s %-9s %-8s %-6s | %-10s %-6s" % ["player", "dir", "all seen r1/r2/r3", "skips", "r4+", "ev/40", "types/run", "surprise", "peak10", "wind share", "wdeath"])
	for name in PROFILES:
		for mode in ["old", "norm", "new"]:
			var acc := {"mix": {}, "mix_n": 0.0, "max_share": [], "miss": {}, "miss_runs": 0.0, "seen": [0.0, 0.0, 0.0], "sk_early": [], "sk_late": [], "ev": 0.0, "ev_skips": 0.0,
					"types": [], "surprise": 0.0, "runs": 0.0, "peak": [], "gust": 0.0, "events": 0.0, "wdeath": 0.0, "late_runs": 0.0}
			for i in players:
				rng.seed = seed * 100003 + i * 31 + name.length()
				plain_old = mode == "norm"
				_player(PROFILES[name], runs, mode == "new", acc)
			var n := float(players)
			acc["peak"].sort()
			print("%-10s %-4s | %4.0f%% %4.0f%% %4.0f%% | %6.1f %5.1f | %5.2f %9.2f %7.1f%% %6d | %9.1f%% %6.1f" % [
				name, mode, 100.0 * acc["seen"][0] / n, 100.0 * acc["seen"][1] / n, 100.0 * acc["seen"][2] / n,
				_mean(acc["sk_early"]), _mean(acc["sk_late"]), 40.0 * acc["ev"] / maxf(1.0, acc["ev_skips"]),
				_mean(acc["types"]), 100.0 * acc["surprise"] / acc["runs"], acc["peak"][int(acc["peak"].size() * 0.9)],
				100.0 * acc["gust"] / maxf(1.0, acc["events"]), 100.0 * acc["wdeath"] / maxf(1.0, acc["late_runs"])])
			if mode == "new":
				mix_rows.append(_mix_row(name, acc))
	print("")
	print("Event mix, runs 4+ (current director). share = share of all events; top = 90th percentile of the")
	print("biggest single-type share in a run with 6+ events; missing = runs of 40+ skips without that type")
	print("%-10s | %-38s | %-5s | %s" % ["player", "share LONG QUICK wind pattern RUSH", "top", "missing LONG / QUICK / wind"])
	for r in mix_rows:
		print(r)
	quit()


func _mean(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s / maxf(1.0, float(a.size()))


func _player(p: Dictionary, runs: int, new_dir: bool, acc: Dictionary) -> void:
	var sk = Skill.new()
	var met := {}  # mechanic -> hops met (for the surprise)
	var seen := {}
	for r in runs:
		var sd: float = float(p["sd"]) * (1.0 + float(p["learn"]) * exp(-float(r) / 8.0))
		line = ""
		var res := _run(p, sd, sk, met, seen, new_dir, r)
		if trace and new_dir and r < 3 and acc["runs"] < 12:
			print("  run %d: %s (%d skips)" % [r + 1, line, res["skips"]])
		if r < 3:
			acc["sk_early"].append(res["skips"])
			if seen.size() >= Skill.TEACH_ORDER.size():
				acc["seen"][r] += 1.0
		else:
			acc["sk_late"].append(res["skips"])
			acc["ev"] += res["ev60"]
			acc["ev_skips"] += mini(60, res["skips"])
			if res["skips"] >= 60:
				acc["types"].append(res["types"])
			acc["late_runs"] += 1.0
			if res["cause"] in ["tailwind", "headwind"]:
				acc["wdeath"] += 1.0
			acc["gust"] += res["gusts"]
			_mix(acc, res)
			acc["events"] += res["events"]
		acc["runs"] += 1.0
		if res["surprise"]:
			acc["surprise"] += 1.0
		acc["peak"].append(res["peak"])


func _run(p: Dictionary, sd_run: float, sk, met: Dictionary, seen: Dictionary, new_dir: bool, run_i: int) -> Dictionary:
	var d = Director.new() if new_dir else OldDirector.new()
	d.rng.seed = rng.randi()
	if new_dir:
		d.teach = sk.teaching()
		d.unseen = sk.unseen() if d.teach else []
		d.skill = sk.director_weights()
		d.avoid_first = String(sk.d["killer"])
	else:
		d.newbie = run_i < 3 and not plain_old
	d.reset()
	sk.begin_run()
	var rush = RushScript.new()
	rush.rng.seed = rng.randi()
	rush.reset()
	var skips := 0
	var combo := 0
	var best_combo := 0
	var near_streak := 0
	var energy := 0
	var energy_saved := false
	var pending := 0
	var pattern_due := 0
	var pattern_kind := 0
	var pattern_armed := false
	var pattern_breaks := 0
	var cur_pattern := false
	var gust := 0
	var gust_kind := ""
	var speed_hops := 0
	var win := Main.PERFECT_WINDOW
	var tc := 0
	var hop := Main.FIRST_HOP_TIME
	var event := ""
	var starts: Array = []
	var types := {}
	var kinds := {}
	var ev60 := 0
	var gusts := 0
	var events := 0
	var surprise_at := -100
	var weak: Dictionary = p["weak"]
	while true:
		var level := mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		var nw := maxf(Main.NEAR_WINDOW_MIN, Main.NEAR_WINDOW - Main.NEAR_STEP * maxi(0, level - Main.TIGHTEN_FROM + 1))
		if new_dir and d.teach:
			nw *= Director.TEACH_NEAR
		var sd := sd_run * (1.0 + 0.4 * clampf((0.6 - hop) / 0.3, 0.0, 1.0))
		var mechs := []
		if cur_pattern:
			mechs.append("pattern")
		match event:
			"break_long":
				mechs.append("long")
			"break_quick":
				mechs.append("quick")
			"tailwind", "headwind", "rush":
				mechs.append(event)
		if speed_hops > 0:
			mechs.append("speed_up")
		for m in mechs:
			sd *= float(EVENT_SD.get(m, 1.0)) * float(weak.get(m, 1.0))
			var k: String = m if m != "tailwind" and m != "headwind" else "gust"
			if int(met.get(k, 0)) < SURPRISE_HOPS:
				sd *= SURPRISE
			met[k] = int(met.get(k, 0)) + 1
		sd *= 1.0 + float(skips) / 220.0
		var e := rng.randfn(0.0, sd) / 1000.0
		var grade := 2 if absf(e) <= win else (1 if absf(e) <= nw else 0)
		if grade == 1 and near_streak + 1 >= Main.HEAVY_SINK:
			grade = 0
		sk.record(grade, e * 1000.0, mechs)
		if speed_hops > 0 and grade > 0:
			speed_hops -= 1
		if grade == 0:
			var killer := ""
			if not mechs.is_empty():
				killer = {"tailwind": "gust", "headwind": "gust"}.get(mechs[0], mechs[0])
			sk.end_run(best_combo, killer)
			var peak := 0
			for s in starts:
				var c := 0
				for s2 in starts:
					if s2 >= s and s2 < s + 10:
						c += 1
				peak = maxi(peak, c)
			return {"kinds": kinds, "skips": skips, "ev60": ev60, "types": types.size(), "surprise": skips - surprise_at <= 2,
					"peak": peak, "gusts": gusts, "events": events, "cause": event}
		skips += 1
		var perfect := grade == 2
		if perfect:
			combo += 1
			best_combo = maxi(best_combo, combo)
			near_streak = 0
			energy += 1
		else:
			combo = 0
			near_streak += 1
			if energy >= Main.ENERGY_SHOW and not energy_saved:
				energy_saved = true
			else:
				energy = 0
				energy_saved = false
		if perfect:
			tc += 1
			if tc >= Main.PERFECT_TIGHTEN_EVERY:
				tc = 0
				win = maxf(Main.PERFECT_WINDOW_MIN, win - Main.PERFECT_TIGHTEN_STEP)
			if energy >= Main.ENERGY_FULL:
				energy = 0
				energy_saved = false
				sk.flight()
		else:
			tc = 0
			win += (Main.PERFECT_WINDOW - win) * 0.5
		var base_hop := Main.base_hop_time(skips)
		hop = base_hop * float(Main.HEAVY_TIME[near_streak])
		event = ""
		cur_pattern = false
		# Same in-run tension and relax rule as the game (main.gd _update_tension)
		if new_dir:
			var t := clampf(float(combo - sk.streak_from()) / 10.0, 0.0, 1.0)
			if energy >= Main.ENERGY_SHOW:
				t = maxf(t, 0.8 * float(energy - Main.ENERGY_SHOW) / float(Main.ENERGY_FULL - Main.ENERGY_SHOW))
			d.tension = t
			if near_streak == 2:
				d.relax()
		var rr: Dictionary = rush.step(perfect, near_streak < 2, gust > 0, skips, 0.0)
		hop *= float(rr["factor"])
		var running := false
		if pending != 0:
			event = "break_long" if pending > 0 else "break_quick"
			if pattern_breaks > 0:
				pattern_breaks -= 1
				cur_pattern = true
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
		d.advance(skips, base_hop, busy, 0.0)
		var picked := ""
		if not busy:
			var qs := Main.quick_share(Main.base_hop_time(skips + 1))
			picked = String(d.pick(near_streak < 2, false, qs, level, p.get("w", {}), 0.0))
			match picked:
				"long":
					pending = 1
				"quick":
					pending = -1
				"pattern":
					pending = 1
					pattern_armed = true
					pattern_breaks = 2
					pattern_kind = -1 if Main.quick_share(Main.base_hop_time(skips + 3)) > 0.1 else 1
				"gust":
					var tw: float = sk.weight("tailwind") if new_dir else 1.0
					var hw: float = sk.weight("headwind") if new_dir else 1.0
					gust_kind = "tailwind" if rng.randf() < tw / (tw + hw) else "headwind"
					gust = Main.GUST_HOPS - 1
					event = gust_kind
				"rush":
					rush.request()
		var shown := picked
		if d.speed_up(level, base_hop, Main.FLOOR_HOP, busy or picked != ""):
			speed_hops = 3
			if not seen.has("speed_up"):
				shown = "speed_up" if shown == "" else shown
				seen["speed_up"] = true
				surprise_at = skips
		if new_dir and d.introduced != "":
			sk.mark_seen(d.introduced)
			line += " %s@%d" % [d.introduced, skips]
		if picked != "":
			if not seen.has(picked):
				seen[picked] = true
				surprise_at = skips + 1
			events += 1
			if picked == "gust":
				gusts += 1
			if skips <= 60:
				ev60 += 1
				types[picked] = true
			kinds[picked] = int(kinds.get(picked, 0)) + 1
			starts.append(skips)
		if event == "break_quick":
			hop = Main.quick_hop_time(hop, base_hop)
		elif event != "" and event != "rush":
			hop *= {"break_long": Main.BREAK_LONG, "tailwind": Main.GUST_TAIL, "headwind": Main.GUST_HEAD}[event]
		elif event == "" and not busy and d.resting():
			hop *= Director.REST_SLOW
		if new_dir and d.teach:
			hop *= Director.TEACH_SLOW
	return {}


func _mix(acc: Dictionary, res: Dictionary) -> void:
	var k: Dictionary = res["kinds"]
	var total := 0
	for x in k:
		total += int(k[x])
		acc["mix"][x] = int(acc["mix"].get(x, 0)) + int(k[x])
	acc["mix_n"] += total
	if total >= 6:
		var top := 0
		for x in k:
			top = maxi(top, int(k[x]))
		acc["max_share"].append(float(top) / float(total))
	if int(res["skips"]) >= 40:
		acc["miss_runs"] += 1.0
		for x in ["long", "quick", "gust"]:
			if int(k.get(x, 0)) == 0:
				acc["miss"][x] = float(acc["miss"].get(x, 0.0)) + 1.0


func _mix_row(name: String, acc: Dictionary) -> String:
	var parts := []
	for x in KINDS:
		parts.append("%4.0f%%" % (100.0 * float(acc["mix"].get(x, 0)) / maxf(1.0, acc["mix_n"])))
	var ms: Array = acc["max_share"]
	ms.sort()
	var top := float(ms[int(ms.size() * 0.9)]) if not ms.is_empty() else 0.0
	var miss := []
	for x in ["long", "quick", "gust"]:
		miss.append("%.1f%%" % (100.0 * float(acc["miss"].get(x, 0.0)) / maxf(1.0, acc["miss_runs"])))
	return "%-10s | %s | %4.0f%% | %s" % [name, " ".join(parts), 100.0 * top, " / ".join(miss)]
