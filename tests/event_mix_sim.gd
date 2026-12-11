extends SceneTree
## Event mix and difficulty plateau report. Plays many seeded runs through the real event director
## (scripts/director.gd), RUSH rules (scripts/rush.gd) and the game's rhythm, window, FLY and sink
## rules, with simulated players of different timing skill (no record pressure, no skill profile).
## Prints:
## - per player type: run length, how often each event (wind, LONG, QUICK, pattern, RUSH, SPEED UP)
##   comes per run and per 100 skips, its share, the median skip of its first appearance, and how many
##   runs that reach RUSH distance see no RUSH (by run length),
## - why RUSH is missed: on free skips where RUSH's distance and spacing allow it, how often the
##   budget is below its cost,
## - the difficulty levers by skip, and the chance to survive each 100 skips at the plateau.
## Player model: tap error ~ normal(0, sd), sd grows up to speed_sens at the fastest tempo and by
## the type's multiplier on event hops; a rare attention lapse (LAPSE per tap) is a miss.
## Run: godot --headless --path . -s tests/event_mix_sim.gd -- [--runs=2000]

const Main := preload("res://scripts/main.gd")
const Director := preload("res://scripts/director.gd")
const RushScript := preload("res://scripts/rush.gd")
const Skill := preload("res://scripts/skill.gd")

const LAPSE := 0.001
const BANDS := [[1, 30], [31, 60], [61, 90], [91, 120], [121, 180]]
const PLAYERS := [
	{"name": "new player (first 3 runs)", "sd": 36.0, "teach": true},
	{"name": "casual player", "sd": 34.0, "teach": false},
	{"name": "average player", "sd": 28.0, "teach": false},
	{"name": "good player", "sd": 22.0, "teach": false},
	{"name": "expert player", "sd": 16.0, "teach": false},
]
const SPEED_SENS := 0.6
const WEAK := {"long": 1.25, "quick": 1.35, "gust": 1.2, "rush": 1.2}
const KINDS := ["gust", "long", "quick", "pattern", "rush", "coins", "speed_up"]
const LABEL := {"gust": "wind", "long": "LONG", "quick": "QUICK", "pattern": "LONG+QUICK", "rush": "RUSH", "coins": "GOLD (try)", "speed_up": "SPEED UP"}

var rng := RandomNumberGenerator.new()
var max_skips := 100000
## Try-out of a reward event (coins over the next landing spots): starts after this many quiet skips
## (0 = off), at most once every COIN_SPACE skips, lasts COIN_HOPS skips at the normal rhythm
var coins_after := 0
const COIN_HOPS := 5
const COIN_SPACE := 20
const COIN_FROM := 8
## FLY value check (--fly): the landing tap after a long flight is LAND_K times less precise (an
## unusual, long timing) and the slower breather hops after it AFTER_K times
var fly_mode := false
var land_k := 1.5
const AFTER_K := 1.15
## Variants: no_fly = never lift off (the gauge just empties); fly_pay "old" (50 x multiplier),
## "level" (grows with the speed level like a PERFECT's points), "half" (half that growth);
## land_grace = an EARLY/LATE landing keeps the combo and the landing's EARLY/LATE window is 1.5x
var no_fly := false
var fly_pay := "old"
var land_grace := false
var fs := {}


func _init() -> void:
	var runs := 4000
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--runs="):
			runs = int(v)
		elif a == "--fly":
			fly_mode = true
		elif a.begins_with("--land-k="):
			land_k = float(v)
		elif a == "--no-fly":
			no_fly = true
		elif a.begins_with("--fly-pay="):
			fly_pay = v
		elif a == "--land-grace":
			land_grace = true
		elif a.begins_with("--coins="):
			coins_after = int(v)
	if fly_mode:
		for p in PLAYERS.slice(2):
			_fly_report(p, runs)
		quit(0)
		return
	for p in PLAYERS:
		_report(p, runs)
	_plateau(runs)
	quit(0)


func _report(p: Dictionary, runs: int) -> void:
	var lens := []
	var tot := {}
	var firsts := {}
	var rush_none := {"<30": [0, 0], "30-59": [0, 0], "60-99": [0, 0], "100+": [0, 0]}
	var gated := 0.0
	var starved := 0.0
	var asked := 0.0
	var skips_all := 0.0
	var meters := []
	var quiet_all := 0.0
	var qmax := []
	var band_ev := [0.0, 0.0, 0.0, 0.0, 0.0]
	var band_sk := [0.0, 0.0, 0.0, 0.0, 0.0]
	var scores := []
	for k in KINDS:
		tot[k] = 0.0
		firsts[k] = []
	for i in runs:
		rng.seed = 1000 + i
		var unseen := []
		var teach := bool(p["teach"])
		if teach:
			# Three onboarding runs in a row, carrying what is still unseen
			unseen = Skill.TEACH_ORDER.duplicate()
			for r in 2:
				var pre := _run(p, true, unseen)
				unseen = pre["unseen"]
		var r := _run(p, teach, unseen)
		var n: int = r["skips"]
		lens.append(n)
		scores.append(r["score"])
		skips_all += n
		meters.append(r["meters"])
		quiet_all += float(r["quiet"])
		qmax.append(r["quiet_max"])
		for b in BANDS.size():
			var lo: int = BANDS[b][0]
			var hi: int = BANDS[b][1]
			band_sk[b] += float(clampi(n - lo + 1, 0, hi - lo + 1))
		for at_skip in r["ev_at"]:
			for b in BANDS.size():
				if at_skip >= BANDS[b][0] and at_skip <= BANDS[b][1]:
					band_ev[b] += 1.0
		gated += r["rush_gated"]
		asked += r["rush_asked"]
		starved += r["rush_starved"]
		for k in KINDS:
			tot[k] += float(r["count"][k])
			if r["first"].has(k):
				firsts[k].append(r["first"][k])
		var b := "<30" if n < 30 else ("30-59" if n < 60 else ("60-99" if n < 100 else "100+"))
		rush_none[b][1] += 1
		if int(r["count"]["rush"]) == 0:
			rush_none[b][0] += 1
	lens.sort()
	scores.sort()
	var nr := float(runs)
	var all_ev := 0.0
	for k in KINDS:
		all_ev += tot[k]
	print("\n== %s (%d runs%s)" % [p["name"], runs, ", the 3rd onboarding run" if p["teach"] else ""])
	meters.sort()
	var bl := "  events per 100 skips (wind, LONG, QUICK, LONG+QUICK, RUSH) by skip:"
	for b in BANDS.size():
		bl += "  %d-%d %s" % [BANDS[b][0], BANDS[b][1], ("%.1f" % (100.0 * band_ev[b] / band_sk[b])) if band_sk[b] >= 3000.0 else "-"]
	qmax.sort()
	print("  quiet skips (nothing running): %.0f%% of all skips | longest quiet stretch per run: median %d, 90%% %d" % [
		100.0 * quiet_all / skips_all, qmax[runs / 2], qmax[runs * 9 / 10]])
	print("  run distance in meters: median %d | 90%% %d" % [meters[runs / 2], meters[runs * 9 / 10]])
	print(bl)
	print("  run length in skips: median %d | 25%% %d | 75%% %d | 90%% %d   (score median %d, 90%% %d)" % [
		lens[runs / 2], lens[runs / 4], lens[runs * 3 / 4], lens[runs * 9 / 10], scores[runs / 2], scores[runs * 9 / 10]])
	print("  %-11s %8s %9s %7s %12s" % ["event", "per run", "per 100", "share", "first (med)"])
	for k in KINDS:
		var f: Array = firsts[k]
		f.sort()
		print("  %-11s %8.2f %9.1f %6.0f%% %12s" % [LABEL[k], tot[k] / nr, 100.0 * tot[k] / skips_all,
			100.0 * tot[k] / maxf(1.0, all_ev), str(f[f.size() / 2]) if not f.is_empty() else "-"])
	print("  all events  %8.2f %9.1f" % [all_ev / nr, 100.0 * all_ev / skips_all])
	var line := "  runs with NO RUSH, by run length:"
	for b in rush_none:
		if rush_none[b][1] > 0:
			line += "  %s skips %.0f%% (of %d%%)" % [b, 100.0 * rush_none[b][0] / rush_none[b][1], roundi(100.0 * rush_none[b][1] / nr)]
	print(line)
	print("  RUSH picked by the director %.2f per run, actually started %.2f (the rest cancelled by a FLY launch or a heavy stone)" % [asked / nr, tot["rush"] / nr])
	print("  free skips where RUSH distance+spacing allow it: %.1f per run, budget too low on %.0f%% of them" % [
		gated / nr, 100.0 * starved / maxf(1.0, gated)])


## Difficulty levers by skip, and survival per 100 skips for runs that reached each point
func _plateau(runs: int) -> void:
	print("\n== difficulty levers by skip (no record pressure)")
	print("  %5s %8s %10s %10s %8s %7s %9s" % ["skip", "hop s", "PERFECT ms", "EARLY/LATE", "budget", "level", "RUSH gap"])
	for s in [1, 10, 20, 30, 45, 60, 75, 90, 110, 140, 200]:
		var level := mini(Main.MAX_LEVEL, 1 + s / Main.LEVEL_EVERY)
		var nw := maxf(Main.NEAR_WINDOW_MIN, Main.NEAR_WINDOW - Main.NEAR_STEP * maxi(0, level - Main.TIGHTEN_FROM + 1))
		var b := minf(Director.BUDGET_MAX, Director.BUDGET_BASE + Director.BUDGET_STEP * s)
		var rg := Director.RUSH_GAP_LATE if level >= Director.RUSH_LATE_LEVEL else Director.RUSH_GAP
		print("  %5d %8.3f %10s %10.0f %8.2f %7d %9d" % [s, Main.base_hop_time(s), "%d-%d" % [roundi(1000.0 * Main.PERFECT_WINDOW_MIN), roundi(1000.0 * Main.PERFECT_WINDOW)], 1000.0 * nw, b, level, rg])
	print("\n== survival: chance to last the next 100 skips, for runs that got there")
	for p in PLAYERS.slice(1):
		var at := {90: [], 110: [], 180: []}
		var reach := {50: 0, 100: 0, 150: 0, 200: 0, 300: 0}
		var survive := {50: 0, 100: 0, 150: 0, 200: 0, 300: 0}
		var n := runs
		for i in n:
			rng.seed = 77000 + i
			var r := _run(p, false, [], 450)
			var len: int = r["skips"]
			for s in at:
				if r["at"].has(s):
					at[s].append(r["at"][s])
			for s in reach:
				if len >= s:
					reach[s] += 1
					if len >= s + 100:
						survive[s] += 1
		var line := "  %-16s" % p["name"]
		for s in reach:
			line += "  %d-%d: %s" % [s, s + 100, ("%.0f%%" % (100.0 * survive[s] / reach[s])) if reach[s] >= 30 else "-"]
		print(line)
		var sl := "    score when the run passes skip"
		for s in at:
			var a: Array = at[s]
			a.sort()
			sl += "  %d: %s" % [s, ("median %d (25%% %d, 75%% %d, mean %d)" % [a[a.size() / 2], a[a.size() / 4], a[a.size() * 3 / 4], _mean(a)]) if a.size() >= 30 else "-"]
		print(sl)


## One run. Returns skips, score, per-type counts, first skip per type, unseen after it, RUSH misses.
func _run(p: Dictionary, teach: bool, unseen: Array, cap := 100000) -> Dictionary:
	var d = Director.new()
	d.rng.seed = rng.randi()
	d.teach = teach
	d.unseen = unseen.duplicate()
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
	var after_left := 0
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
		if flying:
			# Landing a long flight: one tap after a long, unusual hang
			var e := rng.randfn(0.0, sd0 * land_k) / 1000.0
			if rng.randf() < LAPSE:
				e = 0.3
			var lnw := nw * (1.5 if land_grace else 1.0)
			grade = 2 if absf(e) <= win else (1 if absf(e) <= lnw else 0)
			fs["landings"] = fs.get("landings", 0) + 1
			fs["land_" + str(grade)] = fs.get("land_" + str(grade), 0) + 1
			if grade == 1 and combo >= 3:
				fs["land_mult_lost"] = fs.get("land_mult_lost", 0) + 1
			if grade == 0 or (grade == 1 and near + 1 >= Main.HEAVY_SINK):
				fs["after_sinks"] = fs.get("after_sinks", 0) + 1
				break
			if grade == 1 and land_grace:
				grade = 3  # graded EARLY/LATE but keeps the combo (handled below)
			after_left = 4
		else:
			var sd := sd0 * (1.0 + SPEED_SENS * clampf((0.6 - hop) / 0.3, 0.0, 1.0))
			if event != "":
				sd *= float(WEAK.get(event, 1.0))
			var e := rng.randfn(0.0, sd) / 1000.0
			if rng.randf() < LAPSE:
				e = 0.3
			grade = 2 if absf(e) <= win else (1 if absf(e) <= nw else 0)
			if after_left > 0:
				sd *= AFTER_K
				e = rng.randfn(0.0, sd) / 1000.0
				grade = 2 if absf(e) <= win else (1 if absf(e) <= nw else 0)
			if grade == 0 or (grade == 1 and near + 1 >= Main.HEAVY_SINK):
				if after_left > 0:
					fs["after_sinks"] = fs.get("after_sinks", 0) + 1
				break
			if after_left > 0:
				after_left -= 1
				fs["after_skips"] = fs.get("after_skips", 0) + 1
			else:
				fs["normal_skips"] = fs.get("normal_skips", 0) + 1
		var landed_flight := flying
		flying = false
		skips += 1
		var keep := grade == 3
		if keep:
			grade = 1
		var perfect := grade == 2
		var win_tap := win
		var clutch := perfect and near >= 2
		if perfect:
			combo += 1
			near = 0
			energy += 1
			tc += 1
			if tc >= Main.PERFECT_TIGHTEN_EVERY:
				tc = 0
				win = maxf(Main.PERFECT_WINDOW_MIN, win - Main.PERFECT_TIGHTEN_STEP)
		elif keep:
			# Grace landing: graded EARLY/LATE (no PERFECT points), the combo and stone stay
			tc = 0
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
		if no_fly and energy >= Main.ENERGY_FULL:
			energy = 0
			saved = false
		if perfect and energy >= Main.ENERGY_FULL:
			# Long flight: everything running stops, the landing is one tap, then a slower breather
			var fpay := float(Main.FLIGHT_BONUS / Main.FLY_TICKS * mult * Main.FLY_TICKS)
			if fly_pay == "level":
				fpay *= float(2 + level) / 3.0
			elif fly_pay == "half":
				fpay *= float(5 + level) / 6.0
			score += roundi(fpay)
			fs["fly_pts"] = fs.get("fly_pts", 0.0) + fpay
			fs["flights"] = fs.get("flights", 0) + 1
			gust = 0
			rush.abort()
			pending = 0
			pattern_due = 0
			pattern_armed = false
			d.advance(skips, base, true, 0.0)
			energy = 0
			saved = false
			breather = Main.BREATHER_HOPS
			flying = true
			hop = base
			continue
		hop = base * float(Main.HEAVY_TIME[near])
		var calm := breather == 0 and near < 2
		var rr: Dictionary = rush.step(perfect, near < 2, gust > 0 or breather > 0, skips, 0.0)
		if rr["event"] == "escaped":
			score += RushScript.ESCAPE_BONUS * mult
		elif rr["event"] == "start":
			_note(count, first, "rush", skips)
			ev_at.append(skips)
		hop *= float(rr["factor"])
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
		elif pattern_due > 0 and skips >= pattern_due:
			pattern_due = 0
			if calm:
				pending = pattern_kind
			running = pending != 0
		# Coins only hang over the landing spots: they never block or delay another event
		var coin_hop := coins_left > 0
		if coins_left > 0:
			coins_left -= 1
		var busy := running or pattern_due > 0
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
		var quiet_now := event == "" and pending == 0 and gust == 0 and not rush.busy() and coins_left == 0 and not coin_hop and breather == 0 and pattern_due == 0
		if quiet_now:
			quiet_run += 1
			quiet_n += 1
			quiet_max = maxi(quiet_max, quiet_run)
		else:
			quiet_run = 0
		if breather > 0:
			hop *= Main.BREATHER_SLOW if breather == Main.BREATHER_HOPS else 1.1
			breather -= 1
		if event == "quick":
			hop = Main.quick_hop_time(hop, base)
		elif event == "long":
			hop *= Main.BREAK_LONG
		elif event == "gust":
			hop *= gust_kind
		elif event == "" and not busy and d.resting():
			hop *= Director.REST_SLOW
		meters += minf(Main.MAX_SPEED, Main.BASE_SPEED * (1.0 + 0.012 * skips)) * float(Main.DRAG[near]) * hop / Main.PX_PER_METER
	return {"skips": skips, "score": score, "count": count, "first": first, "unseen": d.unseen,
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


## FLY value report: run scores, flights, how landings go and how risky the skips right after are
func _fly_report(p: Dictionary, runs: int) -> void:
	fs = {}
	var scores := []
	var lens := []
	for i in runs:
		rng.seed = 5000 + i
		var r := _run(p, false, [])
		scores.append(r["score"])
		lens.append(r["skips"])
	scores.sort()
	lens.sort()
	var tot := 0.0
	for x in scores:
		tot += float(x)
	var land := float(fs.get("landings", 0))
	var ns := float(fs.get("normal_skips", 1))
	var as_ := float(fs.get("after_skips", 0)) + float(fs.get("after_sinks", 0))
	print("%-15s score mean %6d median %6d | skips median %4d | flights/run %.2f, pts per flight %4d | landing PERFECT %2.0f%% EARLY/LATE %2.0f%% (x2+ lost %2.0f%%) | sink per skip: after a flight %.2f%%, normal %.2f%%" % [
		p["name"], roundi(tot / runs), scores[runs / 2], lens[runs / 2], float(fs.get("flights", 0)) / runs,
		roundi(float(fs.get("fly_pts", 0.0)) / maxf(1.0, float(fs.get("flights", 0)))),
		100.0 * float(fs.get("land_2", 0)) / maxf(1.0, land), 100.0 * float(fs.get("land_1", 0)) / maxf(1.0, land),
		100.0 * float(fs.get("land_mult_lost", 0)) / maxf(1.0, land),
		100.0 * float(fs.get("after_sinks", 0)) / maxf(1.0, as_ + land), 100.0 * (float(runs) - float(fs.get("after_sinks", 0))) / maxf(1.0, ns)])
