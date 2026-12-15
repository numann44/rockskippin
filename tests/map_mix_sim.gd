extends SceneTree
## Per-map gameplay mix (plan study, nothing in the game uses it yet): each map gets its own mix and
## flavour of the EXISTING mechanics (wind, LONG, QUICK, pattern, RUSH, SPEED UP, FLY, combo) and a
## small gold speciality. Plays seeded runs through the real director rules (tests/map_director.gd =
## scripts/director.gd with per-map knobs), RUSH, rhythm, window, FLY and sink rules, with the same
## player model as tests/event_mix_sim.gd, and compares every map with Lake (today's game).
## Uses the game's own profiles (scripts/map_mix.gd) and director. With --check it fails (exit 1) when
## a map's mean score is more than LIMIT percent away from the lake for any player type.
## Player model: tap error ~ normal(0, sd), sd grows at fast tempo (SPEED_SENS) and on event hops
## (WEAK, scaled by how strong the map makes that event); rare attention lapse = miss.
## Run: godot --headless --path . -s tests/map_mix_sim.gd -- [--runs=3000] [--only=space] [--check]

const Main := preload("res://scripts/main.gd")
const Director := preload("res://scripts/director.gd")
const MapMix := preload("res://scripts/map_mix.gd")
const RushScript := preload("res://scripts/rush.gd")
const Gold := preload("res://scripts/gold.gd")

const LAPSE := 0.001
const SPEED_SENS := 0.6
const PLAYERS := [
	{"name": "casual", "sd": 34.0},
	{"name": "average", "sd": 28.0},
	{"name": "good", "sd": 22.0},
]
const WEAK := {"long": 1.25, "quick": 1.35, "gust": 1.2, "rush": 1.2}
const KINDS := ["gust", "long", "quick", "pattern", "rush", "speed_up", "fly"]

## Lake (default) vs each map: the mean score of every player type must stay within LIMIT (percent)
## (2026-12-15: this model PASSED while real play on 0.1.40 differed by up to a third per map; the
## real check is tests/map_parity_check.gd, this limit is only a coarse alarm for the event mix)
const LIMIT := 20.0
const MAPS := ["lake_morning", "tropical_beach", "swamp", "frozen_lake", "candy_land", "chocolate_factory", "lava_volcano", "space"]

var rng := RandomNumberGenerator.new()
var cfg := {}


func _init() -> void:
	var runs := 3000
	var only := ""
	var check := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--only="):
			only = a.get_slice("=", 1)
		elif a == "--check":
			check = true
	var bad := []
	for p in PLAYERS:
		print("\n== %s player (sd %d ms, %d runs per map)" % [p["name"], p["sd"], runs])
		cfg = MapMix.profile("lake_morning")
		var base := _batch(p, runs)
		_line("lake_morning", base, base)
		for m in MAPS:
			if m == "lake_morning" or (only != "" and m != only):
				continue
			cfg = MapMix.profile(m)
			var r := _batch(p, runs)
			_line(m, r, base)
			if absf(_pct(r["mean"], base["mean"])) > LIMIT:
				bad.append("%s %s %+.1f%%" % [m, p["name"], _pct(r["mean"], base["mean"])])
	if check:
		if bad.is_empty():
			print("\nPASS: every map's mean score within +-%.0f%% of the lake" % LIMIT)
		else:
			print("\nFAIL: " + ", ".join(bad))
	quit(1 if check and not bad.is_empty() else 0)


func _line(m: String, r: Dictionary, b: Dictionary) -> void:
	var per := ""
	for k in KINDS:
		per += " %s %.1f" % [k, 100.0 * float(r["count"][k]) / maxf(1.0, r["skips"])]
	print("  %-18s score %6d (%+5.1f%%) med %6d (%+5.1f%%) | skips %5.1f (%+5.1f%%) | gold %5.1f + spec %4.1f = %+5.1f%% | /100 skips:%s | quiet %.0f%%" % [
		m, r["mean"], _pct(r["mean"], b["mean"]), r["med"], _pct(r["med"], b["med"]), r["skips"], _pct(r["skips"], b["skips"]),
		r["gold"], r["spec"], _pct(r["gold"] + r["spec"], b["gold"]), per, 100.0 * r["quiet"]])
	var ev := 0.0
	for k in ["gust", "long", "quick", "pattern", "rush"]:
		ev += float(r["count"][k])
	print("      events/run %.1f | events per 100 skips %.1f | empty skips between events %.1f" % [ev, 100.0 * ev / maxf(1.0, r["skips"]), r["quiet"] * r["skips"] / maxf(1.0, ev)])


func _pct(a: float, b: float) -> float:
	return 100.0 * (a - b) / maxf(1.0, b)


func _batch(p: Dictionary, runs: int) -> Dictionary:
	var scores := []
	var s := 0.0
	var sk := 0.0
	var g := 0.0
	var sp := 0.0
	var q := 0.0
	var count := {}
	for k in KINDS:
		count[k] = 0.0
	for i in runs:
		rng.seed = 7000 + i
		var r := _run(p)
		scores.append(r["score"])
		s += float(r["score"])
		sk += float(r["skips"])
		g += float(r["gold"])
		sp += float(r["spec"])
		q += float(r["quiet"])
		for k in KINDS:
			count[k] += float(r["count"][k])
	scores.sort()
	for k in KINDS:
		count[k] /= runs
	return {"mean": s / runs, "med": float(scores[runs / 2]), "skips": sk / runs, "gold": g / runs,
		"spec": sp / runs, "count": count, "quiet": q / maxf(1.0, sk)}


func _weak(kind: String) -> float:
	var w := float(WEAK.get(kind, 1.0))
	var amp := 1.0
	match kind:
		"gust":
			amp = float(cfg["gust_amp"])
		"long":
			amp = (float(cfg["long_f"]) - 1.0) / (Main.BREAK_LONG - 1.0)
		"quick":
			amp = float(cfg["quick_scale"])
		"rush":
			amp = float(cfg["rush_power"])
	return 1.0 + (w - 1.0) * amp


func _run(p: Dictionary) -> Dictionary:
	var d = Director.new()
	d.rng.seed = rng.randi()
	d.apply(cfg)
	d.reset()
	var rush = RushScript.new()
	rush.rng.seed = rng.randi()
	rush.power_scale = float(cfg["rush_power"])
	rush.reset()
	var count := {}
	for k in KINDS:
		count[k] = 0
	var ef := int(cfg["energy_full"])
	var es := int(cfg["energy_show"])
	var steps: Array = Main.MULT_STEPS
	var tempo := float(cfg["tempo"])
	var ptsk := float(cfg["points"])
	var skips := 0
	var score := 0
	var combo := 0
	var near := 0
	var energy := 0
	var saved := false
	var flying := false
	var breather := 0
	var win := Main.PERFECT_WINDOW
	var tc := 0
	var hop := Main.FIRST_HOP_TIME
	var event := ""
	var pending := 0
	var pattern_due := 0
	var pattern_kind := 0
	var pattern_armed := false
	var gust := 0
	var gust_kind := 1.0
	var gust_clean := true
	var quiet := 0
	var spec := 0.0
	var top_mult_hits := 0
	var meters := 0.0
	var sd0: float = p["sd"]
	while skips < 100000:
		var level := mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		var nw := maxf(Main.NEAR_WINDOW_MIN, Main.NEAR_WINDOW - Main.NEAR_STEP * maxi(0, level - Main.TIGHTEN_FROM + 1))
		var grade := 2
		if not flying:
			var sd := sd0 * (1.0 + SPEED_SENS * clampf((0.6 - hop) / 0.3, 0.0, 1.0))
			if event != "":
				sd *= _weak(event)
			var e := rng.randfn(0.0, sd) / 1000.0
			if rng.randf() < LAPSE:
				e = 0.3
			grade = 2 if absf(e) <= win else (1 if absf(e) <= nw else 0)
			if grade == 0:
				break
			if grade == 1 and near + 1 >= Main.HEAVY_SINK:
				break
		var landed_flight := flying
		flying = false
		skips += 1
		var perfect := grade == 2
		var win_tap := win
		var clutch := perfect and near >= 2
		# Gold speciality counters (event hops landed)
		if event == "gust" and not perfect:
			gust_clean = false
		if perfect and event == "quick" and cfg["gold"] == "quick":
			spec += 1.0
		if perfect and event == "long" and cfg["gold"] == "long":
			spec += 1.0
		if perfect:
			combo += 1
			near = 0
			energy += 1
			tc += 1
			if tc >= Main.PERFECT_TIGHTEN_EVERY:
				tc = 0
				win = maxf(Main.PERFECT_WINDOW_MIN, win - Main.PERFECT_TIGHTEN_STEP)
		else:
			combo = 0
			near += 1
			tc = 0
			win += (Main.PERFECT_WINDOW - win) * 0.5
			if energy >= es and not saved:
				saved = true
			else:
				energy = 0
				saved = false
		var mult := 1
		for st in steps:
			if combo >= int(st):
				mult += 1
		if combo == int(steps[steps.size() - 1]):
			top_mult_hits += 1
		level = mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		var pb := Main.POINTS_PERFECT + level - 1
		var pts := (pb + roundi(pb * maxf(0.0, (Main.PERFECT_WINDOW - win_tap) * 1000.0) * Main.TIGHT_BONUS_PER_MS)) * mult if perfect else Main.POINTS_NEAR + level - 1
		if rush.active:
			pts *= RushScript.SCORE_MULT
		if clutch:
			pts += Main.CLUTCH_BONUS * mult
		score += maxi(1, roundi(pts * ptsk))
		var t := clampf(float(combo - 10) / 10.0, 0.0, 1.0)
		if energy >= es:
			t = maxf(t, 0.8 * float(energy - es) / float(maxi(1, ef - es)))
		d.tension = t
		if near == 2:
			d.relax()
		var base := Main.base_hop_time(skips) * tempo
		event = ""
		if perfect and energy >= ef:
			score += roundi(int(cfg["flight_bonus"]) * mult * ptsk)
			count["fly"] += 1
			if cfg["gold"] == "fly":
				spec += 2.0
			gust = 0
			rush.abort()
			pending = 0
			pattern_due = 0
			pattern_armed = false
			d.advance(skips, base, true, 0.0)
			energy = 0
			saved = false
			breather = int(cfg["breather"])
			flying = true
			hop = base
			continue
		hop = base * float(Main.HEAVY_TIME[near])
		var calm := breather == 0 and near < 2
		var rr: Dictionary = rush.step(perfect, near < 2, gust > 0 or breather > 0, skips, 0.0)
		if rr["event"] == "escaped":
			score += roundi(RushScript.ESCAPE_BONUS * mult * ptsk)
			if cfg["gold"] == "rush":
				spec += 2.0
		elif rr["event"] == "start":
			count["rush"] += 1
		var rf := float(rr["factor"])
		hop *= rf
		var running := false
		if pending != 0:
			event = "long" if pending > 0 else "quick"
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
			event = "gust"
			running = true
			if gust == 0 and cfg["gold"] == "wind":
				spec += 1.0
		elif pattern_due > 0 and skips >= pattern_due:
			pattern_due = 0
			if calm:
				pending = pattern_kind
			running = pending != 0
		var busy := running or pattern_due > 0
		d.advance(skips, base, busy, 0.0)
		if landed_flight:
			d.flight_landed()
		if d.speed_up(level, base, Main.FLOOR_HOP * tempo, busy):
			count["speed_up"] += 1
		if not busy:
			var qs := minf(0.85, Main.quick_share(Main.base_hop_time(skips + 1) * tempo) * float(cfg["qshare"]))
			var pick: String = d.pick(calm, false, qs, level, {}, 0.0)
			match pick:
				"long":
					pending = 1
				"quick":
					pending = -1
				"pattern":
					pending = 1
					pattern_armed = true
					if cfg["gold"] == "pattern":
						spec += 1.0
					pattern_kind = -1 if Main.quick_share(Main.base_hop_time(skips + 3)) > 0.1 else 1
				"gust":
					gust = int(cfg["gust_hops"]) - 1
					gust_clean = true
					gust_kind = Main.GUST_TAIL if rng.randf() < 0.5 else Main.GUST_HEAD
					event = "gust"
				"rush":
					rush.request()
			if pick != "" and pick != "rush":
				count[pick] += 1
		if event == "" and pending == 0 and gust == 0 and not rush.busy() and breather == 0 and pattern_due == 0:
			quiet += 1
		if breather > 0:
			hop *= Main.BREATHER_SLOW if breather == int(cfg["breather"]) else 1.1
			breather -= 1
		if event == "quick":
			hop = MapMix.quick_time(hop, Main.quick_hop_time(hop, base), float(cfg["quick_scale"]), Main.QUICK_FLOOR)
		elif event == "long":
			hop *= float(cfg["long_f"])
		elif event == "gust":
			hop *= 1.0 + (gust_kind - 1.0) * float(cfg["gust_amp"])
		elif event == "" and not busy and d.resting():
			hop *= Director.REST_SLOW
		meters += float(cfg["speed"]) * minf(Main.MAX_SPEED, Main.BASE_SPEED * (1.0 + 0.012 * skips)) * float(Main.DRAG[near]) * hop / Main.PX_PER_METER
	if cfg["gold"] == "distance":
		spec += floorf(meters / float(MapMix.DISTANCE_STEP))
	return {"skips": skips, "score": score, "gold": Gold.for_score(score), "spec": spec, "count": count, "quiet": quiet}
