extends SceneTree
## Per-map gameplay mix (plan study, nothing in the game uses it yet): each map gets its own mix and
## flavour of the EXISTING mechanics (wind, LONG, QUICK, pattern, RUSH, SPEED UP, FLY, combo) and a
## small gold speciality. Plays seeded runs through the real director rules (tests/map_director.gd =
## scripts/director.gd with per-map knobs), RUSH, rhythm, window, FLY and sink rules, with the same
## player model as tests/event_mix_sim.gd, and compares every map with Lake (today's game).
## Player model: tap error ~ normal(0, sd), sd grows at fast tempo (SPEED_SENS) and on event hops
## (WEAK, scaled by how strong the map makes that event); rare attention lapse = miss.
## Run: godot --headless --path . -s tests/map_mix_sim.gd -- [--runs=3000] [--only=beach]

const Main := preload("res://scripts/main.gd")
const MapDirector := preload("res://tests/map_director.gd")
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

const BASE := {
	"rotation": ["long", "quick", "gust", "pattern", "rush"], "fav": "",
	"w": {}, "rush_from": 20, "rush_gap": 18, "rush_gap_late": 16, "rush_cost": 2.0,
	"budget": 1.0, "share_cap": 0.4, "pattern_level": 3,
	"gust_hops": 5, "gust_amp": 1.0, "long_f": 1.6, "quick_scale": 1.0, "qshare": 1.0,
	"rush_power": 1.0, "rush_mult": 2, "escape_bonus": 8,
	"energy_full": 12, "energy_show": 6, "flight_bonus": 50, "breather": 3,
	"mult_steps": [3, 6, 10, 15], "tempo": 1.0, "gold": "",
}

## Per-map knobs (only what differs from BASE)
var MAPS := {
	"lake": {},
	"beach": {"rotation": ["gust", "long", "gust", "quick", "gust", "rush"], "fav": "gust", "share_cap": 0.6,
		"gust_hops": 6, "gust_amp": 0.72, "w": {"gust": 3.0, "pattern": 0.3}, "gold": "wind"},
	"swamp": {"rotation": ["quick", "long", "quick", "gust", "quick", "pattern", "rush"], "fav": "quick", "share_cap": 0.6,
		"qshare": 1.7, "quick_scale": 0.95, "w": {"quick": 2.0, "gust": 0.5}, "budget": 1.15, "gold": "quick"},
	"frozen": {"rotation": ["long", "long", "gust", "long", "quick", "rush"], "fav": "long", "share_cap": 0.6,
		"long_f": 1.8, "w": {"long": 2.0, "quick": 0.5}, "budget": 1.18, "gold": "long"},
	"candy": {"rotation": ["pattern", "quick", "pattern", "long", "gust", "rush"], "fav": "pattern", "share_cap": 0.55,
		"w": {"pattern": 3.0}, "quick_scale": 1.0, "budget": 1.4, "pattern_level": 1, "gold": "pattern"},
	"chocolate": {"energy_full": 10, "energy_show": 5, "flight_bonus": 30, "budget": 1.3, "gold": "fly"},
	"lava": {"rotation": ["rush", "long", "rush", "quick", "gust", "rush"], "fav": "rush", "share_cap": 0.6,
		"rush_from": 10, "rush_gap": 9, "rush_gap_late": 8, "rush_cost": 1.5, "rush_power": 0.9, "budget": 0.95,
		"w": {"rush": 2.0}, "gold": "rush"},
	"space": {"long_f": 1.9, "quick_scale": 1.15, "rush_power": 1.1, "breather": 4, "w": {"long": 1.6, "gust": 0.0},
		"rotation": ["long", "quick", "long", "pattern", "rush"], "fav": "long", "share_cap": 0.5,
		"budget": 1.3, "gold": "fly_space"},
}

var rng := RandomNumberGenerator.new()
var cfg := {}


func _init() -> void:
	var runs := 3000
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--only="):
			only = a.get_slice("=", 1)
		elif a.begins_with("--set="):
			# --set=map:key=value (numbers only), for quick tuning
			var spec := a.substr(6)
			var m := spec.get_slice(":", 0)
			var kv := spec.get_slice(":", 1)
			MAPS[m][kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
	for p in PLAYERS:
		print("\n== %s player (sd %d ms, %d runs per map)" % [p["name"], p["sd"], runs])
		cfg = _cfg("lake")
		var base := _batch(p, runs)
		_line("lake", base, base)
		for m in MAPS:
			if m == "lake" or (only != "" and m != only):
				continue
			cfg = _cfg(m)
			_line(m, _batch(p, runs), base)
	quit(0)


func _cfg(m: String) -> Dictionary:
	var c := BASE.duplicate(true)
	for k in MAPS[m]:
		c[k] = MAPS[m][k]
	return c


func _line(m: String, r: Dictionary, b: Dictionary) -> void:
	var per := ""
	for k in KINDS:
		per += " %s %.1f" % [k, 100.0 * float(r["count"][k]) / maxf(1.0, r["skips"])]
	print("  %-9s score %6d (%+5.1f%%) med %6d (%+5.1f%%) | skips %5.1f (%+5.1f%%) | gold %5.1f + spec %4.1f = %+5.1f%% | /100 skips:%s | quiet %.0f%%" % [
		m, r["mean"], _pct(r["mean"], b["mean"]), r["med"], _pct(r["med"], b["med"]), r["skips"], _pct(r["skips"], b["skips"]),
		r["gold"], r["spec"], _pct(r["gold"] + r["spec"], b["gold"]), per, 100.0 * r["quiet"]])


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
	var d = MapDirector.new()
	d.rng.seed = rng.randi()
	d.rotation = cfg["rotation"].duplicate()
	d.fav = cfg["fav"]
	for k in cfg["w"]:
		d.w_mult[k] = float(cfg["w"][k])
	d.rush_from = int(cfg["rush_from"])
	d.rush_gap = int(cfg["rush_gap"])
	d.rush_gap_late = int(cfg["rush_gap_late"])
	d.rush_cost = float(cfg["rush_cost"])
	d.budget_mult = float(cfg["budget"])
	d.share_cap = float(cfg["share_cap"])
	d.pattern_level = int(cfg["pattern_level"])
	d.reset()
	var rush = RushScript.new()
	rush.rng.seed = rng.randi()
	rush.reset()
	var count := {}
	for k in KINDS:
		count[k] = 0
	var ef := int(cfg["energy_full"])
	var es := int(cfg["energy_show"])
	var steps: Array = cfg["mult_steps"]
	var tempo := float(cfg["tempo"])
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
			pts *= int(cfg["rush_mult"])
		if clutch:
			pts += Main.CLUTCH_BONUS * mult
		score += pts
		var t := clampf(float(combo - 10) / 10.0, 0.0, 1.0)
		if energy >= es:
			t = maxf(t, 0.8 * float(energy - es) / float(maxi(1, ef - es)))
		d.tension = t
		if near == 2:
			d.relax()
		var base := Main.base_hop_time(skips) * tempo
		event = ""
		if perfect and energy >= ef:
			score += int(cfg["flight_bonus"]) / Main.FLY_TICKS * mult * Main.FLY_TICKS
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
			score += int(cfg["escape_bonus"]) * mult
			if cfg["gold"] == "rush":
				spec += 2.0
		elif rr["event"] == "start":
			count["rush"] += 1
		var rf := float(rr["factor"])
		if rf < 1.0:
			rf = 1.0 - (1.0 - rf) * float(cfg["rush_power"])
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
			var qs := minf(0.85, Main.quick_share(Main.base_hop_time(skips + 1)) * float(cfg["qshare"]))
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
			var qh := Main.quick_hop_time(hop, base)
			hop = hop - (hop - qh) * float(cfg["quick_scale"])
		elif event == "long":
			hop *= float(cfg["long_f"])
		elif event == "gust":
			hop *= 1.0 + (gust_kind - 1.0) * float(cfg["gust_amp"])
		elif event == "" and not busy and d.resting():
			hop *= MapDirector.REST_SLOW
		meters += minf(Main.MAX_SPEED, Main.BASE_SPEED * (1.0 + 0.012 * skips)) * float(Main.DRAG[near]) * hop / Main.PX_PER_METER
	if cfg["gold"] == "combo":
		spec += 2.0 * top_mult_hits
	if cfg["gold"] == "fly_space":
		spec += floorf(meters / 250.0)
	return {"skips": skips, "score": score, "gold": Gold.for_score(score), "spec": spec, "count": count, "quiet": quiet}
