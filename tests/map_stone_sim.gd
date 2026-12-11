extends SceneTree
## Map signature events + stone perks: what they do to score, run length and gold.
## Plays seeded runs through the real director/RUSH/rhythm rules (same player model as
## tests/event_mix_sim.gd) and compares each map event and each stone perk family against today.
## A map event takes a share (Signature.SHARE, --q=) of the director's wind/LONG/QUICK picks (the real
## director rule), so the event count and budget stay; it plays its hop phrase on the next landings.
## --only=<map key prefix> runs one map; --hops=a,b,c tries another phrase for it.
## Run: godot --headless --path . -s tests/map_stone_sim.gd -- [--runs=3000]

const Main := preload("res://scripts/main.gd")
const Director := preload("res://scripts/director.gd")
const RushScript := preload("res://scripts/rush.gd")
const Skill := preload("res://scripts/skill.gd")
const Gold := preload("res://scripts/gold.gd")
const Signature := preload("res://scripts/signature.gd")

const LAPSE := 0.001
const SPEED_SENS := 0.6
const KINDS := ["gust", "long", "quick", "pattern", "rush", "coins", "speed_up", "sig"]
const PLAYERS := [
	{"name": "casual", "sd": 34.0},
	{"name": "average", "sd": 28.0},
	{"name": "good", "sd": 22.0},
]
## Extra tap spread on event hops (same as event_mix_sim), and on map event hops
const WEAK := {"long": 1.25, "quick": 1.35, "gust": 1.2, "rush": 1.2, "sig": 1.2}
## Eased versions (stone perks): the event is milder, so a little less extra spread
const WEAK_EASED := {"long": 1.18, "quick": 1.27, "gust": 1.1, "rush": 1.13}
const WIND_EASE := 0.5
const LONG_EASED := 1.45
const QUICK_EASE := 0.75
const RUSH_EASE := 0.7

const MAPS := {
	"lake (none)": [],
	"beach SURF!": [1.15, 1.3, 0.8],
	"swamp BLOOP!": [1.3, 0.8, 1.3],
	"frozen SLIDE!": [0.85, 0.85],
	"candy BOING!": [0.6, 1.5],
	"chocolate FLOW!": [1.1, 0.92, 0.85],
	"lava BLAST!": [1.9, 0.75],
	"space ZERO-G": [1.35, 1.35, 0.8],
}
const PERKS := ["", "wind", "long", "quick", "rush", "fly"]

var rng := RandomNumberGenerator.new()
var sig: Array = []
var sig_q := Signature.SHARE
var perk := ""
var maps_only := false
var only := ""
var try_hops: Array = []
var coins_after := 0
const COIN_HOPS := 5
const COIN_SPACE := 20
const COIN_FROM := 8


func _init() -> void:
	var runs := 3000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--only="):
			only = a.get_slice("=", 1)
		elif a.begins_with("--hops="):
			try_hops = Array(a.get_slice("=", 1).split(",")).map(func(x): return float(x))
		elif a == "--maps-only":
			maps_only = true
		elif a.begins_with("--q="):
			sig_q = float(a.get_slice("=", 1))
	for p in PLAYERS:
		print("\n== %s player (%d runs each)" % [p["name"], runs])
		sig = []
		perk = ""
		var base := _batch(p, runs)
		print("  %-18s score mean %6d median %6d | skips mean %5.1f | gold mean %5.1f" % ["TODAY", base["mean"], base["med"], base["skips"], base["gold"]])
		for m in MAPS:
			sig = MAPS[m]
			if only != "" and not String(m).begins_with(only):
				continue
			if not try_hops.is_empty():
				sig = try_hops
			if sig.is_empty():
				continue
			var r := _batch(p, runs)
			print("  %-18s score %+5.1f%% (median %+5.1f%%) | skips %+5.1f%% | gold %+5.1f%% | map events/run %.2f" % [m,
				_pct(r["mean"], base["mean"]), _pct(r["med"], base["med"]), _pct(r["skips"], base["skips"]), _pct(r["gold"], base["gold"]), r["sig"]])
		sig = []
		for k in PERKS:
			if k == "" or maps_only:
				continue
			perk = k
			var r := _batch(p, runs)
			print("  %-18s score %+5.1f%% (median %+5.1f%%) | skips %+5.1f%% | gold %+5.1f%%" % ["perk " + k,
				_pct(r["mean"], base["mean"]), _pct(r["med"], base["med"]), _pct(r["skips"], base["skips"]), _pct(r["gold"], base["gold"])])
		perk = ""
	quit(0)


func _pct(a: float, b: float) -> float:
	return 100.0 * (a - b) / maxf(1.0, b)


func _weak(kind: String) -> float:
	if perk != "":
		var map := {"wind": "gust", "long": "long", "quick": "quick", "rush": "rush"}
		if map.get(perk, "") == kind:
			return float(WEAK_EASED[kind])
	return float(WEAK.get(kind, 1.0))


func _batch(p: Dictionary, runs: int) -> Dictionary:
	var scores := []
	var sk := 0.0
	var g := 0.0
	var s := 0.0
	var sg := 0.0
	for i in runs:
		rng.seed = 5000 + i
		var r := _run(p, false, [])
		scores.append(r["score"])
		s += float(r["score"])
		sk += float(r["skips"])
		g += float(r["gold"])
		sg += float(r["sig"])
	scores.sort()
	return {"mean": s / runs, "med": float(scores[runs / 2]), "skips": sk / runs, "gold": g / runs, "sig": sg / runs}


## One run. Returns skips, score, per-type counts, first skip per type, unseen after it, RUSH misses.
func _run(p: Dictionary, teach: bool, unseen: Array, cap := 100000) -> Dictionary:
	var sig_left: Array = []
	var perfects := 0
	var flights := 0
	var escapes := 0
	var sig_n := 0
	var d = Director.new()
	d.rng.seed = rng.randi()
	d.teach = teach
	d.unseen = unseen.duplicate()
	d.sig_share = 0.0 if sig.is_empty() else sig_q
	d.reset()
	var rush = RushScript.new()
	rush.rng.seed = rng.randi()
	rush.reset()
	var count := {}
	for k in KINDS:
		count[k] = 0
	var first := {}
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
	var gated := 0
	var starved := 0
	var requested := 0
	var score_at := {}
	var quiet_run := 0
	var quiet_n := 0
	var quiet_max := 0
	var coins_left := 0
	var last_coins := -1000
	var ev_at := []
	var meters := Main.FIRST_HOP_DIST / Main.PX_PER_METER
	var sd0: float = p["sd"]
	while skips < cap:
		var level := mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		var nw := maxf(Main.NEAR_WINDOW_MIN, Main.NEAR_WINDOW - Main.NEAR_STEP * maxi(0, level - Main.TIGHTEN_FROM + 1))
		if teach:
			nw *= Director.TEACH_NEAR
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
		if perfect:
			perfects += 1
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
			if energy >= Main.ENERGY_SHOW and not saved:
				saved = true
			else:
				energy = 0
				saved = false
		var mult := 1
		for st in Main.MULT_STEPS:
			if combo >= int(st):
				mult += 1
		level = mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		# Same points as main.gd: level, the PERFECT window at the tap, multiplier, RUSH double, clutch
		var pb := Main.POINTS_PERFECT + level - 1
		var pts := (pb + roundi(pb * maxf(0.0, (Main.PERFECT_WINDOW - win_tap) * 1000.0) * Main.TIGHT_BONUS_PER_MS)) * mult if perfect else Main.POINTS_NEAR + level - 1
		if rush.active:
			pts *= RushScript.SCORE_MULT
		if clutch:
			pts += Main.CLUTCH_BONUS * mult
		score += pts
		if skips in [90, 110, 180]:
			score_at[skips] = score
		var t := clampf(float(combo - 10) / 10.0, 0.0, 1.0)
		if energy >= Main.ENERGY_SHOW:
			t = maxf(t, 0.8 * float(energy - Main.ENERGY_SHOW) / float(Main.ENERGY_FULL - Main.ENERGY_SHOW))
		d.tension = t
		if near == 2:
			d.relax()
		var base := Main.base_hop_time(skips)
		if teach:
			base *= Director.TEACH_SLOW
		event = ""
		if perfect and energy >= Main.ENERGY_FULL:
			# Long flight: everything running stops, the next landing is free, then a slower breather
			score += Main.FLIGHT_BONUS / Main.FLY_TICKS * mult * Main.FLY_TICKS
			flights += 1
			sig_left = []
			gust = 0
			rush.abort()
			pending = 0
			pattern_due = 0
			pattern_armed = false
			d.advance(skips, base, true, 0.0)
			energy = 0
			saved = false
			breather = Main.BREATHER_HOPS + (1 if perk == "fly" else 0)
			flying = true
			hop = base
			continue
		hop = base * float(Main.HEAVY_TIME[near])
		var calm := breather == 0 and near < 2
		var rr: Dictionary = rush.step(perfect, near < 2, gust > 0 or breather > 0, skips, 0.0)
		if rr["event"] == "escaped":
			escapes += 1
			score += RushScript.ESCAPE_BONUS * mult
		elif rr["event"] == "start":
			_note(count, first, "rush", skips)
			ev_at.append(skips)
		var rf := float(rr["factor"])
		if perk == "rush" and rf < 1.0:
			rf = 1.0 - (1.0 - rf) * RUSH_EASE
		hop *= rf
		var running := false
		var sig_m := 0.0
		if not sig_left.is_empty():
			sig_m = float(sig_left.pop_front())
			event = "sig"
			running = true
		elif pending != 0:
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
		elif pattern_due > 0 and skips >= pattern_due:
			pattern_due = 0
			if calm:
				pending = pattern_kind
			running = pending != 0
		# Coins only hang over the landing spots: they never block or delay another event
		var coin_hop := coins_left > 0
		if coins_left > 0:
			coins_left -= 1
		var busy := running or pattern_due > 0 or not sig_left.is_empty()
		d.advance(skips, base, busy, 0.0)
		if landed_flight:
			d.flight_landed()
		if d.speed_up(level, base, Main.FLOOR_HOP, busy):
			_note(count, first, "speed_up", skips)
		if not busy:
			var qs := Main.quick_share(Main.base_hop_time(skips + 1))
			# Would RUSH be allowed here apart from its budget?
			var rgap := Director.RUSH_GAP_LATE if level >= Director.RUSH_LATE_LEVEL else Director.RUSH_GAP
			if calm and not d.speed_pending and skips + 1 >= Director.RUSH_FROM and skips - d.last_rush >= rgap and skips - d.last_busy > Director.GAP + d.extra_gap and not (teach and "rush" in d.unseen):
				gated += 1
				if d.budget < float(Director.COST["rush"]):
					starved += 1
			var pick: String = d.pick(calm, false, qs, level, {}, 0.0)
			if pick == "sig":
				sig_left = sig.duplicate()
				sig_n += 1
			match pick:
				"long":
					pending = 1
				"quick":
					pending = -1
				"pattern":
					pending = 1
					pattern_armed = true
					pattern_kind = -1 if Main.quick_share(Main.base_hop_time(skips + 3)) > 0.1 else 1
				"gust":
					gust = Main.GUST_HOPS - 1
					gust_kind = Main.GUST_TAIL if rng.randf() < 0.5 else Main.GUST_HEAD
					event = "gust"
				"rush":
					rush.request()
			if pick == "" and coins_after > 0 and calm and coins_left == 0 and skips >= COIN_FROM and quiet_run >= coins_after and skips - last_coins >= COIN_SPACE and not d.speed_pending:
				coins_left = COIN_HOPS
				last_coins = skips
				count["coins"] += 1
				ev_at.append(skips)
			if pick == "rush":
				requested += 1
			elif pick != "":
				_note(count, first, pick, skips)
				ev_at.append(skips)
		var quiet_now := sig_left.is_empty() and event == "" and pending == 0 and gust == 0 and not rush.busy() and coins_left == 0 and not coin_hop and breather == 0 and pattern_due == 0
		if quiet_now:
			quiet_run += 1
			quiet_n += 1
			quiet_max = maxi(quiet_max, quiet_run)
		else:
			quiet_run = 0
		if breather > 0:
			hop *= Main.BREATHER_SLOW if breather == Main.BREATHER_HOPS else 1.1
			breather -= 1
		if event == "sig":
			hop = maxf(minf(hop, Main.QUICK_FLOOR), hop * sig_m) if sig_m < 1.0 else hop * sig_m
		elif event == "quick":
			var qh := Main.quick_hop_time(hop, base)
			hop = qh if perk != "quick" else hop - (hop - qh) * QUICK_EASE
		elif event == "long":
			hop *= Main.BREAK_LONG if perk != "long" else LONG_EASED
		elif event == "gust":
			hop *= gust_kind if perk != "wind" else 1.0 + (gust_kind - 1.0) * WIND_EASE
		elif event == "" and not busy and d.resting():
			hop *= Director.REST_SLOW
		meters += minf(Main.MAX_SPEED, Main.BASE_SPEED * (1.0 + 0.012 * skips)) * float(Main.DRAG[near]) * hop / Main.PX_PER_METER
	var gold := Gold.total(Gold.breakdown({"skips": skips, "perfects": perfects, "rush_clears": escapes, "flights": flights}))
	return {"gold": gold, "sig": sig_n, "skips": skips, "score": score, "count": count, "first": first, "unseen": d.unseen,
		"rush_gated": gated, "rush_starved": starved, "rush_asked": requested, "at": score_at,
		"ev_at": ev_at, "meters": roundi(meters), "quiet": quiet_n, "quiet_max": quiet_max}


func _note(count: Dictionary, first: Dictionary, k: String, skips: int) -> void:
	count[k] += 1
	if not first.has(k):
		first[k] = skips


func _mean(a: Array) -> int:
	var t := 0.0
	for x in a:
		t += float(x)
	return roundi(t / maxf(1.0, a.size()))
