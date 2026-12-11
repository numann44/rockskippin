extends SceneTree
## Focused check of the record pressure (scripts/adaptive.gd): one mature player whose record pressure
## is at its strongest, playing many runs with a fixed record and nothing learned between runs.
## Prints, for the current and another adaptive version (--old=res://path.gd), with the system off and on:
## - the chance to reach a target score with record A and with record B (the same score should be
##   about as hard whatever the record is),
## - after passing the record: the event pressure and timing levers skip by skip, and the chance to
##   get 15% past the record.
##
## Run:  godot --headless --path . -s tests/record_ease_sim.gd -- [--runs=3000] [--sd=22] [--target=800]
##       [--rec-a=750] [--rec-b=1000] [--old=res://tests/old_adaptive.gd]
## It never touches the real save file.

const Main := preload("res://scripts/main.gd")
const RushScript := preload("res://scripts/rush.gd")
const Director := preload("res://scripts/director.gd")
const Skill := preload("res://scripts/skill.gd")

var rng := RandomNumberGenerator.new()
var steps := []


func _init() -> void:
	var runs := 3000
	var sd := 22.0
	var target := 800
	var rec_a := 750
	var rec_b := 1000
	var old_path := ""
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--runs="):
			runs = int(v)
		elif a.begins_with("--sd="):
			sd = float(v)
		elif a.begins_with("--target="):
			target = int(v)
		elif a.begins_with("--rec-a="):
			rec_a = int(v)
		elif a.begins_with("--rec-b="):
			rec_b = int(v)
		elif a.begins_with("--old="):
			old_path = v
	var p := {
		"bias": 0.0, "speed_sens": 0.6, "choke": 1.1, "edge": "",
		"weak": {"break_long": 1.3, "break_quick": 1.4, "tailwind": 1.3, "headwind": 1.2, "rush": 1.15},
	}
	var versions := [["new", load("res://scripts/adaptive.gd")]]
	if old_path != "":
		versions.push_front(["old", load(old_path)])
	print("player timing spread %.0f ms, %d runs per line, record pressure at its strongest" % [sd, runs])
	var off_done := false
	for ver in versions:
		for on in [false, true]:
			if not on and off_done:
				continue
			var label: String = ("system off" if not on else "%s, on" % ver[0])
			for rec in [rec_a, rec_b]:
				var hit := 0
				var passed := 0
				var past15 := 0
				var after := []  # per skip after passing: [n, pressure, window ms, speed, near]
				for i in 16:
					after.append([0, 0.0, 0.0, 0.0, 0.0])
				for r in runs:
					rng.seed = r * 7919 + 13
					var ad = _profile(ver[1], rec)
					if ad.begin_run.get_argument_count() >= 4:
						ad.begin_run(rng, 1.0e9, on, rec)
					else:
						ad.begin_run(rng, 1.0e9, on)
					var res := _run(p, ad, sd, on)
					if int(res["score"]) >= target:
						hit += 1
					if int(res["score"]) > rec:
						passed += 1
						if int(res["score"]) >= roundi(rec * 1.15):
							past15 += 1
					var k := -1
					for s in steps:
						if k < 0 and int(s[0]) > rec:
							k = 0
						if k >= 0 and k < 16:
							var row: Array = after[k]
							row[0] += 1
							row[1] += float(s[1])
							row[2] += float(s[2]) * 1000.0
							row[3] += float(s[3])
							row[4] += float(s[4])
							k += 1
				print("%-12s record %5d | reach %d: %5.1f%% | pass record: %5.1f%% | of those, reach +15%%: %5.1f%%" % [
					label, rec, target, 100.0 * hit / runs, 100.0 * passed / runs, 100.0 * past15 / maxi(1, passed)])
				if on:
					var line := "             skips past the record:"
					for j in [0, 1, 2, 3, 4, 6, 9, 12]:
						var row: Array = after[j]
						var n := maxf(1.0, float(row[0]))
						line += "  +%d: ev x%.2f win %+.1fms spd x%.3f" % [j + 1, 1.0 + 0.5 * row[1] / n, row[2] / n, row[3] / n] if j < 3 else "  +%d: ev x%.2f" % [j + 1, 1.0 + 0.5 * row[1] / n]
					print(line)
					var ramp := "             before the record (event budget):"
					for share in [0.6, 0.7, 0.8, 0.85, 0.9, 0.95, 1.0]:
						var ad2 = _profile(ver[1], rec)
						rng.seed = 5
						if ad2.begin_run.get_argument_count() >= 4:
							ad2.begin_run(rng, 1.0e9, true, rec)
						else:
							ad2.begin_run(rng, 1.0e9, true)
						ad2.jitter = 1.0
						for t in 20:
							ad2.step(roundi(rec * share), Main.PERFECT_WINDOW)
						ramp += "  %d%%: x%.2f win %+.1fms" % [roundi(share * 100.0), 1.0 + 0.5 * float(ad2.levers["pressure"]), float(ad2.levers["window"]) * 1000.0]
					print(ramp)
		off_done = true
	quit()


## A mature, plateaued player well ahead of the target pace: the record pressure at its strongest
func _profile(script: GDScript, rec: int):
	var ad = script.new()
	ad.d["total_runs"] = 80
	ad.d["days_played"] = 10
	ad.d["best_skips"] = 150
	ad.d["best_score"] = rec
	ad.d["plateau"] = 1.0
	ad.d["pressure"] = 1.0
	ad.d["runs_since_record"] = 3
	var recent := []
	for i in 20:
		recent.append({"score": roundi(rec * (0.8 + 0.02 * (i % 10))), "taps": 60, "err_mean": 0.0, "err_sd": 22.0})
	ad.d["recent"] = recent
	return ad


## One run with the game's timing and scoring rules (no flights' camera, no visuals)
func _run(p: Dictionary, ad, sd_run: float, enabled: bool) -> Dictionary:
	steps = []
	var skips := 0
	var score := 0
	var combo := 0
	var best_combo := 0
	var near_streak := 0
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
			return {"score": score, "skips": skips, "streak": best_combo, "cause": "SPLASH!" if e < 0.0 else "SUNK!"}
		if grade == 1 and near_streak + 1 >= Main.HEAVY_SINK:
			return {"score": score, "skips": skips, "streak": best_combo, "cause": "TOO HEAVY!"}
		skips += 1
		var perfect := grade == 2
		var clutch := false
		if perfect:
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
			steps.append([score, float(ad.levers["pressure"]), float(ad.levers["window"]), float(ad.levers["speed"]), float(ad.levers["near"])])
	return {}
