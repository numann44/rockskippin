extends SceneTree
## Plays whole runs in the REAL game (scenes/main.tscn) on every map with a simulated player whose
## taps have a random timing error, and compares the maps. This is the check that tests/map_mix_sim.gd
## (a model of the game) could not be: what the game itself does with each map's mix.
##
## Per map it reports the mean / median score, skips per run, the base rhythm (seconds per skip) at
## several distances, SPEED UP count and events per 100 skips. With --check it fails (exit 1) when:
## - a map's mean score for any player type is more than LIMIT percent away from the lake's, or
## - on any map the rhythm stops getting faster before LATE_AT (skip 260), or events / SPEED UP stop coming
##   in a long run (the class of bug where a merge broke the director's wave reset).
##
## Player model (same as tests/map_mix_sim.gd): tap error ~ normal(0, sd) ms, sd grows when the hop
## is short (SPEED_SENS) and on event hops (WEAK).
## Quick regression (every map, long runs, the rhythm and events must keep coming, ~2 min):
##   godot --headless --path . --fixed-fps 240 -s tests/map_parity_check.gd -- --autoplay --players=steady --runs=2 --max-skips=300 --check
## Score comparison (slow: about an hour; the mean only settles with 100+ runs per map):
##   godot --headless --path . --fixed-fps 240 -s tests/map_parity_check.gd -- --autoplay --runs=100 [--players=average,good] [--maps=swamp,space] [--check]

const Main := preload("res://scripts/main.gd")
const Themes := preload("res://scripts/themes.gd")

const SPEED_SENS := 0.6
const LAPSE := 0.001
## "steady" is a near-perfect player for the quick regression run (long runs on every map)
const PLAYERS := {"casual": 34.0, "average": 28.0, "good": 22.0, "expert": 16.0, "steady": 6.0}
## The score comparison needs many runs (scores have a long tail): only checked from this many runs,
## except for the steady player, whose runs all reach --max-skips (same skips = same score on every map)
const PARITY_RUNS := 100
const WEAK := {"break_long": 1.25, "break_quick": 1.35, "tailwind": 1.2, "headwind": 1.2, "rush": 1.2}
const LIMIT := 12.0
## Distances at which the base rhythm is sampled
const AT := [10, 50, 100, 150, 200, 250, 300]

var main: Node
var maps: Array = []
var players: Array = ["average", "good"]
var runs := 40
var max_skips := 600
var check := false

var mi := 0
var pi := 0
var run_i := 0
var rng := RandomNumberGenerator.new()
var tap_at := 0.0
var planned := false
var last_skips := 0
var restart_wait := 0
## Per batch
var scores: Array = []
var skips_l: Array = []
var base_at := {}
var ev_total := 0
var skip_total := 0
var speed_ups := 0
var flights := 0
var long_runs := 0
var long_events_late := 0
var long_skips_late := 0
var results := {}
var problems: Array = []
var start_ms := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--players="):
			players = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--maps="):
			maps = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--max-skips="):
			max_skips = int(a.get_slice("=", 1))
		elif a == "--check":
			check = true
	if maps.is_empty():
		for t in Themes.all():
			maps.append(String(t["id"]))
	rng.seed = 12345
	start_ms = Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	main.autoplay_taps = false
	main.album_off = true
	root.add_child(main)
	current_scene = main
	restart_wait = -1


func _theme_index(id: String) -> int:
	var all := Themes.all()
	for i in all.size():
		if String(all[i]["id"]) == id:
			return i
	return 0


func _begin_batch() -> void:
	scores = []
	skips_l = []
	base_at = {}
	ev_total = 0
	skip_total = 0
	speed_ups = 0
	flights = 0
	long_runs = 0
	long_events_late = 0
	long_skips_late = 0
	run_i = 0
	var id := String(maps[mi])
	main.theme_index = _theme_index(id)
	main.theme_cfg = Themes.all()[main.theme_index]
	main.map_selected = main.theme_index
	_start_run()


func _start_run() -> void:
	main.best_score = 0
	main._reset()
	main._throw()
	last_skips = 0
	planned = false
	rng.seed = 1000 * run_i + 7 + 100000 * pi


var ev_seen := 0
var su_seen := 0
var late_ev_start := 0


func _process(_delta: float) -> bool:
	if restart_wait < 0:
		# (the first batch starts once main.gd is ready)
		restart_wait = 0
		_begin_batch()
		return false
	if restart_wait > 0:
		restart_wait -= 1
		if restart_wait == 0:
			_next()
		return false
	if main.state == Main.State.FLYING:
		if main.skips != last_skips:
			_on_skip()
			last_skips = main.skips
			planned = false
		if main.skips >= max_skips:
			_end_run()
			return false
		if main.pending == Main.Grade.NONE:
			if not planned:
				planned = true
				var sd0: float = PLAYERS[players[pi]]
				var hop: float = main.hop_time
				var sd := sd0 * (1.0 + SPEED_SENS * clampf((0.6 - hop) / 0.3, 0.0, 1.0))
				sd *= float(WEAK.get(String(main.cur_event), 1.0))
				tap_at = rng.randfn(0.0, sd) / 1000.0
				if rng.randf() < LAPSE:
					tap_at = 1.0
			var ts: float = main._judge_scale()
			var now_err: float = -main._time_to_touchdown() / ts
			if main.in_contact:
				now_err = main.contact_real
			if now_err >= tap_at:
				main._on_tap(false)
	elif main.state == Main.State.RESULT or (main.state == Main.State.READY and main.skips > 0):
		_end_run()
	return false


func _on_skip() -> void:
	var n: int = main.skips
	if n in AT:
		var arr: Array = base_at.get(n, [])
		arr.append(float(main.cur_base_hop))
		base_at[n] = arr
	if main.director.events != ev_seen:
		ev_seen = main.director.events
	if n == 110:
		late_ev_start = main.director.events


func _end_run() -> void:
	var n: int = main.skips
	scores.append(int(main.score))
	skips_l.append(n)
	ev_total += int(main.director.events)
	skip_total += n
	speed_ups += int(main.director.shown_level) - 1
	if n >= 220:
		long_runs += 1
		long_events_late += int(main.director.events) - late_ev_start
		long_skips_late += n - 110
	run_i += 1
	ev_seen = 0
	late_ev_start = 0
	main.state = Main.State.READY
	restart_wait = 2


func _next() -> void:
	if run_i < runs:
		_start_run()
		return
	_report()
	mi += 1
	if mi >= maps.size():
		mi = 0
		pi += 1
		if pi >= players.size():
			_finish()
			return
	_begin_batch()


func _mean(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s / maxf(1.0, float(a.size()))


func _median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2]) if b.size() > 0 else 0.0


func _report() -> void:
	var id := String(maps[mi])
	var p := String(players[pi])
	var r := {"mean": _mean(scores), "med": _median(scores), "skips": _mean(skips_l)}
	results["%s/%s" % [p, id]] = r
	var base := results.get("%s/%s" % [p, "lake_morning"], r) as Dictionary
	var d: float = (float(r["mean"]) / maxf(1.0, float(base["mean"])) - 1.0) * 100.0
	var rh := ""
	for n in AT:
		if base_at.has(n):
			rh += " %d:%.3f" % [n, _mean(base_at[n])]
	var late := "-"
	if long_skips_late > 0:
		late = "%.1f" % (100.0 * long_events_late / long_skips_late)
	print("%-8s %-18s score %6.0f (%+6.1f%%) med %6.0f | skips %6.1f | ev/100 %4.1f late ev/100 %s | levels shown %4.1f | rhythm%s | %ds" % [
		p, id, r["mean"], d, r["med"], r["skips"], 100.0 * ev_total / maxf(1, skip_total), late,
		float(speed_ups) / maxf(1, runs), rh, (Time.get_ticks_msec() - start_ms) / 1000])
	if id != "lake_morning" and (runs >= PARITY_RUNS or p == "steady") and absf(d) > LIMIT:
		problems.append("%s %s: mean score %+.1f%% vs lake" % [p, id, d])
	# The rhythm must still be getting faster up to FLOOR_AT on every map
	if base_at.has(50) and base_at.has(100) and _mean(base_at[100]) >= _mean(base_at[50]) - 0.02:
		problems.append("%s %s: rhythm not getting faster (50: %.3f, 100: %.3f)" % [p, id, _mean(base_at[50]), _mean(base_at[100])])
	# ...and keeps getting a little faster after it, up to LATE_AT
	if base_at.has(150) and base_at.has(250) and _mean(base_at[250]) >= _mean(base_at[150]) - 0.01:
		problems.append("%s %s: rhythm flat after skip 110 (150: %.3f, 250: %.3f)" % [p, id, _mean(base_at[150]), _mean(base_at[250])])
	if long_skips_late > 0 and 100.0 * long_events_late / long_skips_late < 8.0:
		problems.append("%s %s: events thin out late in long runs (%.1f per 100)" % [p, id, 100.0 * long_events_late / long_skips_late])
	if p == "steady":
		if long_skips_late <= 0:
			problems.append("%s %s: no run got past skip 220" % [p, id])
		if float(speed_ups) / maxf(1, runs) < 5.0:
			problems.append("%s %s: SPEED UP shown only %.1f times per run" % [p, id, float(speed_ups) / maxf(1, runs)])


func _finish() -> void:
	if problems.is_empty():
		print("PASS")
	else:
		for s in problems:
			print("FAIL: " + s)
	quit(1 if check and not problems.is_empty() else 0)
