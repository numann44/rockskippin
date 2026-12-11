extends SceneTree
## Simulation for the hidden adaptive record system (scripts/adaptive.gd).
##
## Builds a population of simulated players (timing precision, early/late bias, learning curve,
## consistency, play pattern, reaction to near misses, and edge cases), plays every player's runs twice
## with the same random seed, once with the system off and once on, and prints a table per archetype.
##
## Run:  godot --headless --path . -s tests/adaptive_sim.gd -- [--players=400] [--runs=150] [--seed=1]
##       [--adaptive=res://path/to/other_adaptive.gd] (compare another version) [--trace=N]
## It never touches the real save file.
##
## Columns: rec = records per player, first15 = records in the first 15 runs, wait = runs between
## records once the player is mature (median / 90th percentile, an unbroken wait at the end counts too),
## >15 = share of waits longer than 15 runs, nm/rec = near misses per record, best on/off = final best
## with the system vs without, peak win = most the PERFECT window moved (narrower / wider, ms),
## peak speed = most the rhythm sped up.

const Main := preload("res://scripts/main.gd")
const RushScript := preload("res://scripts/rush.gd")
const Director := preload("res://scripts/director.gd")
const Skill := preload("res://scripts/skill.gd")

const PRECISION := {"sharp": 14.0, "good": 20.0, "mid": 27.0, "sloppy": 36.0}
const BIAS := {"none": 0.0, "early": -9.0, "late": 9.0}
const LEARNING := ["fast", "slow", "plateau", "declining"]
const CONSISTENCY := {"steady": 0.06, "streaky": 0.2}
const PATTERN := ["binge", "daily", "weekly"]
const REACTION := ["retry", "quit", "tilt"]
const EDGE := ["", "", "", "", "", "", "expert", "never50", "lucky", "framedrops"]

var rng := RandomNumberGenerator.new()
var Adaptive: GDScript = load("res://scripts/adaptive.gd")
## Pressure dropped to 0 without enough near misses (softening must never reset it)
var reset_violations := 0
## Mature runs (system on) that started with pressure / with help / with neither
var runs_pressure := 0
var runs_help := 0
var runs_neutral := 0
## Records by how they came (system on, mature): cheap = within 5 runs of the last one, hard = after 15+
var cheap_gains := []
var cheap_next := []
var hard_gains := []
var hard_next := []
## --trace=N prints the decisions for player N, run by run
var trace := -1
var trace_now := false


func _init() -> void:
	var players := 400
	var runs := 150
	var seed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--trace="):
			trace = int(a.get_slice("=", 1))
		elif a.begins_with("--adaptive="):
			Adaptive = load(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed = int(a.get_slice("=", 1))
	var t0 := Time.get_ticks_msec()
	var rows := {}
	var gains_on := [0, 0, 0, 0, 0]
	var gains_off := [0, 0, 0, 0, 0]
	var mgains_on := [0, 0, 0, 0, 0]
	var mgains_off := [0, 0, 0, 0, 0]
	var meta := RandomNumberGenerator.new()
	meta.seed = seed
	for p in players:
		var arch := _make_player(meta)
		var s := meta.randi()
		var off := _play(arch, runs, s, false)
		trace_now = p == trace
		if trace_now:
			print(arch)
		var on := _play(arch, runs, s, true)
		trace_now = false
		for key in [arch["edge"] if arch["edge"] != "" else "normal", "learn:" + arch["learning"], "prec:" + arch["precision"], "react:" + arch["reaction"], "play:" + arch["pattern"], "ALL"]:
			if not rows.has(key):
				rows[key] = {"n": 0, "off": [], "on": []}
			rows[key]["n"] += 1
			rows[key]["off"].append(off)
			rows[key]["on"].append(on)
		_gain_hist(off["gains"], gains_off)
		_gain_hist(on["gains"], gains_on)
		_gain_hist(off["mgains"], mgains_off)
		_gain_hist(on["mgains"], mgains_on)
	print("players %d x runs %d, seed %d, %.1f s" % [players, runs, seed, (Time.get_ticks_msec() - t0) / 1000.0])
	print("%-16s %4s | %-46s | %-46s | %s" % ["archetype", "n", "OFF: rec  first15  wait med/p90  >15  >30", "ON:  rec  first15  wait med/p90  >15  >30", "nm/rec  best on/off  peak win ms (-/+)  peak speed"])
	var keys := rows.keys()
	keys.sort()
	for k in keys:
		var r: Dictionary = rows[k]
		var a := _agg(r["off"])
		var b := _agg(r["on"])
		print("%-16s %4d | %8.1f %7.1f %7.0f/%-4.0f %5.0f%% %4.0f%% | %8.1f %7.1f %7.0f/%-4.0f %5.0f%% %4.0f%% | %6.2f %11.2f %8.1f/%+.1f %8.1f%%" % [
			k, r["n"], a["records"], a["early"], a["wait_med"], a["wait_p90"], a["over15"] * 100.0, a["over30"] * 100.0,
			b["records"], b["early"], b["wait_med"], b["wait_p90"], b["over15"] * 100.0, b["over30"] * 100.0,
			b["nm"], b["best"] / maxf(1.0, a["best"]), b["peak_win"], b["peak_help"], b["peak_speed"] * 100.0])
	print("pressure reset to 0 without enough near misses: %d times" % reset_violations)
	print("cheap records (<= 5 runs): %d, median gain %.1f%%, median wait for the next %.0f runs" % [cheap_gains.size(), _med(cheap_gains) * 100.0, _med(cheap_next)])
	print("hard-earned records (15+ runs): %d, median gain %.1f%%, median wait for the next %.0f runs" % [hard_gains.size(), _med(hard_gains) * 100.0, _med(hard_next)])
	var tot := maxf(1.0, runs_pressure + runs_help + runs_neutral)
	print("mature runs (on): pressure %.0f%%, help %.0f%%, neither %.0f%%" % [runs_pressure / tot * 100.0, runs_help / tot * 100.0, runs_neutral / tot * 100.0])
	print("record gains off: <3%% %d, 3-15%% %d, 15-30%% %d, 30-60%% %d, 60%%+ %d" % gains_off)
	print("record gains on:  <3%% %d, 3-15%% %d, 15-30%% %d, 30-60%% %d, 60%%+ %d" % gains_on)
	print("mature record gains off: <3%% %d, 3-15%% %d, 15-30%% %d, 30-60%% %d, 60%%+ %d" % mgains_off)
	print("mature record gains on:  <3%% %d, 3-15%% %d, 15-30%% %d, 30-60%% %d, 60%%+ %d" % mgains_on)
	quit()


func _med(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])


func _gain_hist(gains: Array, h: Array) -> void:
	for g in gains:
		var i := 0 if g < 0.03 else (1 if g < 0.15 else (2 if g < 0.3 else (3 if g < 0.6 else 4)))
		h[i] += 1


func _agg(list: Array) -> Dictionary:
	var waits := []
	for r in list:
		waits.append_array(r["waits"])
	waits.sort()
	var over := 0
	for w in waits:
		if w > 15:
			over += 1
	var out := {"wait_med": float(waits[waits.size() / 2]) if waits.size() > 0 else 0.0,
		"wait_p90": float(waits[int(waits.size() * 0.9)]) if waits.size() > 0 else 0.0,
		"over15": float(over) / maxf(1.0, waits.size()),
		"over30": float(waits.filter(func(w): return w > 30).size()) / maxf(1.0, waits.size()),
		"records": 0.0, "early": 0.0, "rpr": 0.0, "stuck": 0.0, "nm": 0.0, "stuck15": 0.0, "best": 0.0, "peak_win": 0.0, "peak_help": 0.0, "peak_speed": 0.0}
	var rpr_n := 0
	for r in list:
		out["records"] += r["records"]
		out["early"] += r["early"]
		out["stuck"] += r["stuck"]
		out["stuck15"] += 1.0 if r["stuck"] > 15 else 0.0
		out["best"] += r["best"]
		out["peak_win"] = minf(out["peak_win"], r["peak_win"])
		out["peak_help"] = maxf(out["peak_help"], r["peak_help"])
		out["peak_speed"] = maxf(out["peak_speed"], r["peak_speed"])
		if r["rpr"] > 0.0:
			out["rpr"] += r["rpr"]
			out["nm"] += r["nm"]
			rpr_n += 1
	var n := float(list.size())
	for k in ["records", "early", "stuck", "stuck15", "best"]:
		out[k] /= n
	out["rpr"] /= maxf(1.0, rpr_n)
	out["nm"] /= maxf(1.0, rpr_n)
	return out


func _pick(r: RandomNumberGenerator, a: Array):
	return a[r.randi() % a.size()]


func _make_player(r: RandomNumberGenerator) -> Dictionary:
	var prec: String = _pick(r, PRECISION.keys())
	var p := {
		"precision": prec, "sd_final": float(PRECISION[prec]) * r.randf_range(0.85, 1.15),
		"bias": float(BIAS[_pick(r, BIAS.keys())]),
		"learning": _pick(r, LEARNING), "consistency": float(CONSISTENCY[_pick(r, CONSISTENCY.keys())]),
		"pattern": _pick(r, PATTERN), "reaction": _pick(r, REACTION), "edge": _pick(r, EDGE),
		"speed_sens": r.randf_range(0.2, 1.0), "choke": r.randf_range(1.0, 1.3),
		"weak": {"break_long": r.randf_range(1.0, 1.6), "break_quick": r.randf_range(1.0, 1.8), "tailwind": r.randf_range(1.0, 1.6), "headwind": r.randf_range(1.0, 1.4), "rush": r.randf_range(1.0, 1.3)},
	}
	if p["edge"] == "expert":
		p["sd_final"] = 10.0
		p["learning"] = "plateau"
		p["precision"] = "sharp"
	elif p["edge"] == "never50":
		p["sd_final"] = 60.0
	return p


## Plays one player's career. Returns the metrics.
func _play(p: Dictionary, runs: int, seed: int, enabled: bool) -> Dictionary:
	rng.seed = seed
	var ad: RefCounted = Adaptive.new()
	var now := 1.8e9
	var tilt := 0
	var records := 0
	var early := 0
	var gains := []
	var mgains := []
	var since := 0
	var stuck := 0
	var mature_records := 0
	var mature_runs := 0
	var mature_nm := 0
	var waits := []
	var last_kind := ""
	var run_i := 0
	var session_left := _session_len(p)
	var pk_win := 0.0
	var pk_help := 0.0
	var pk_speed := 0.0
	while run_i < runs:
		var sd := _sd_for(p, run_i)
		sd *= exp(rng.randfn(0.0, float(p["consistency"])))
		if tilt > 0:
			sd *= 1.15
			tilt -= 1
		var lucky: bool = p["edge"] == "lucky" and run_i == 40
		if lucky:
			sd *= 0.55
		ad.begin_run(rng, now, enabled)
		var mature: bool = ad.maturity() >= 0.5
		if enabled and mature:
			if float(ad.pre_cap) > 0.01:
				runs_pressure += 1
			elif float(ad.pre_cap) < -0.01:
				runs_help += 1
			else:
				runs_neutral += 1
		if trace_now:
			print("run %d sd %.1f  %s" % [run_i, sd, ad.debug_line()])
		var res := _run(p, ad, sd, enabled)
		if trace_now:
			print("   -> score %d skips %d %s  peak intensity window %.1f ms" % [res["score"], res["skips"], res["cause"], ad.run_peak_window * 1000.0])
		pk_win = minf(pk_win, ad.run_peak_window)
		pk_help = maxf(pk_help, ad.run_peak_help)
		pk_speed = maxf(pk_speed, ad.run_peak_speed)
		now += 20.0 + float(res["skips"]) * 0.45
		var old_best := int(ad.d["best_score"])
		var rec: bool = ad.end_run(res["score"], res["skips"], 0, res["streak"], res["cause"], now)
		if enabled and not rec and float(ad.d["pressure"]) <= 0.0 and float(ad.d["near_misses_since_record"]) < ad.attempts():
			reset_violations += 1
		var near: bool = not rec and old_best > 0 and float(res["score"]) >= 0.8 * old_best
		run_i += 1
		since += 1
		if rec:
			records += 1
			if run_i <= 15:
				early += 1
			if old_best > 0:
				gains.append(float(res["score"] - old_best) / float(old_best))
				if mature and run_i > 15:
					mgains.append(gains[gains.size() - 1])
			if mature and run_i > 15:
				mature_records += 1
				mature_runs += since
				waits.append(since)
				if enabled:
					if last_kind == "cheap":
						cheap_next.append(since)
					elif last_kind == "hard":
						hard_next.append(since)
					last_kind = "cheap" if since <= 5 else ("hard" if since >= 15 else "")
					if last_kind == "cheap" and gains.size() > 0:
						cheap_gains.append(gains[gains.size() - 1])
					elif last_kind == "hard" and gains.size() > 0:
						hard_gains.append(gains[gains.size() - 1])
			since = 0
		elif mature and run_i > 15:
			stuck = maxi(stuck, since)
			if near:
				mature_nm += 1
		# Reaction and play pattern
		session_left -= 1
		var quit_now: bool = session_left <= 0
		if near and p["reaction"] == "quit" and rng.randf() < 0.6:
			quit_now = true
			ad.on_quit()
		if near and p["reaction"] == "tilt":
			tilt = 3
		if quit_now:
			now += _break_len(p)
			session_left = _session_len(p)
		else:
			var wait := 2.5 if p["reaction"] == "retry" or rng.randf() < 0.5 else 8.0
			now += wait
			ad.on_retry(now)
	# The open wait at the end counts too (a record that never fell)
	if since > 15:
		waits.append(since)
	return {
		"waits": waits,
		"records": records, "early": early, "gains": gains, "mgains": mgains, "stuck": stuck,
		"rpr": float(mature_runs) / float(mature_records) if mature_records > 0 else 0.0,
		"nm": float(mature_nm) / float(maxi(1, mature_records)) if mature_records > 0 else 0.0,
		"best": float(ad.d["best_score"]), "peak_win": pk_win * 1000.0, "peak_help": pk_help * 1000.0, "peak_speed": pk_speed,
	}


func _session_len(p: Dictionary) -> int:
	match p["pattern"]:
		"binge":
			return 40 + rng.randi() % 30
		"daily":
			return 4 + rng.randi() % 5
	return 6 + rng.randi() % 8


func _break_len(p: Dictionary) -> float:
	match p["pattern"]:
		"binge":
			return 3600.0 * 20.0
		"daily":
			return 3600.0 * rng.randf_range(6.0, 26.0)
	return 86400.0 * rng.randf_range(4.0, 8.0)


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
	return {}
