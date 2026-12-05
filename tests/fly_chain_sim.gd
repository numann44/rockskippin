extends SceneTree
## How free are FLYs? Plays many runs of a strong player through the event director
## (scripts/director.gd) with the game's FLY gauge, flight, breather, event lengths and RUSH rules,
## and prints:
## - events per 100 skips (skips 1-30, 1-60, 60-140), when the first event comes and the longest quiet
##   stretch,
## - FLYs in the first 30 and 60 skips,
## - how often a FLY gauge fills on empty water: no event between a flight's landing and the next
##   liftoff (or, for the first FLY, between the throw and the liftoff).
## Normal play only (onboarding finished, no record pressure, plus one case at full record pressure).
## Run: godot --headless --path . -s tests/fly_chain_sim.gd -- [--runs=3000] [--fail]
## With --fail it exits with code 1 when a limit below is broken (used as a regression check).

const Main := preload("res://scripts/main.gd")
const Director := preload("res://scripts/director.gd")
const RushScript := preload("res://scripts/rush.gd")

## Strong player: chance of a PERFECT on a normal skip and on each event's skip
const P_NORMAL := 0.95
const P_EVENT := {"long": 0.86, "quick": 0.8, "gust": 0.88, "rush": 0.9}
## Regression limits (--fail, no record pressure): share of FLY gauges filled with at most one event
## (0.1.18: 37%), and events per 100 skips in skips 1-30 (0.1.18: 11.2)
const THIN_MAX := 0.2
const EARLY_MIN := 12.5

var problems: Array = []


func _init() -> void:
	var runs := 3000
	var fail := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a == "--fail":
			fail = true
	for c in [["normal, no record pressure", 0.0], ["normal, full record pressure", 1.0]]:
		_case(c[0], runs, c[1])
	if problems.is_empty():
		print("OK")
		quit(0)
	else:
		for p in problems:
			print("PROBLEM ", p)
		quit(1 if fail else 0)


func _case(name: String, runs: int, pressure: float) -> void:
	var ev := {"a": 0.0, "b": 0.0, "c": 0.0}
	var first := []
	var quiet := []
	var fly30 := 0.0
	var fly60 := 0.0
	var fills := 0.0
	var empty := 0.0
	var first_empty := 0.0
	var first_n := 0.0
	var between := 0.0
	var thin := 0.0
	var waits := []
	var sample := ""
	for i in runs:
		var r := _run(140, 5000 + i, pressure)
		var line: String = r["line"]
		ev["a"] += _count(line.substr(0, 30))
		ev["b"] += _count(line.substr(0, 60))
		ev["c"] += _count(line.substr(60, 80))
		first.append(r["first"])
		quiet.append(r["quiet"])
		fly30 += float(r["fly30"])
		fly60 += float(r["fly60"])
		var gauges: Array = r["gauges"]
		for g in gauges.size():
			fills += 1.0
			between += float(gauges[g])
			if int(gauges[g]) == 0:
				empty += 1.0
			if int(gauges[g]) <= 1:
				thin += 1.0
			if g == 0:
				first_n += 1.0
				if int(gauges[g]) == 0:
					first_empty += 1.0
		waits.append_array(r["waits"])
		if i == 0:
			sample = line
	waits.sort()
	first.sort()
	quiet.sort()
	var n := float(runs)
	print("== %s (%d runs, strong player)" % [name, runs])
	for j in range(0, 120, 40):
		print("    %3d  %s" % [j + 1, sample.substr(j, 40)])
	print("  events per 100 skips: skips 1-30 %.1f | 1-60 %.1f | 61-140 %.1f" % [
		100.0 * ev["a"] / (n * 30.0), 100.0 * ev["b"] / (n * 60.0), 100.0 * ev["c"] / (n * 80.0)])
	print("  first event at skip (median) %d | longest quiet (median / worst) %d / %d" % [
		first[runs / 2], quiet[runs / 2], quiet[runs - 1]])
	print("  FLYs per run: first 30 skips %.2f | first 60 skips %.2f" % [fly30 / n, fly60 / n])
	print("  FLY gauges filled on empty water: %.0f%% (first FLY %.0f%%) | events per gauge %.2f" % [
		100.0 * empty / maxf(1.0, fills), 100.0 * first_empty / maxf(1.0, first_n), between / maxf(1.0, fills)])
	var wsum := 0.0
	for w in waits:
		wsum += float(w)
	print("  FLY gauges with at most one event: %.0f%% | skips from a flight's landing to the next event: mean %.1f, median %d" % [
		100.0 * thin / maxf(1.0, fills), wsum / maxf(1.0, waits.size()), int(waits[waits.size() / 2]) if not waits.is_empty() else 0])
	if pressure == 0.0:
		if thin / maxf(1.0, fills) > THIN_MAX:
			problems.append("%s: %.0f%% of FLY gauges filled with at most one event (max %.0f%%)" % [
				name, 100.0 * thin / fills, 100.0 * THIN_MAX])
		if 100.0 * ev["a"] / (n * 30.0) < EARLY_MIN:
			problems.append("%s: only %.1f events per 100 skips in skips 1-30" % [name, 100.0 * ev["a"] / (n * 30.0)])


## Events started in a timeline (a wind gust counts once)
func _count(line: String) -> float:
	var c := 0.0
	for j in line.length():
		var ch := line[j]
		if ch == "L" or ch == "Q" or ch == "!" or (ch == "W" and (j == 0 or line[j - 1] != "W")):
			c += 1.0
	return c


## One run of up to n skips. Letters: . normal, L LONG, Q QUICK, W wind, ! RUSH warning, R RUSH,
## r RUSH breather, F flight, b breather after a flight, ~ rest, x sank (the rest of the line is blank)
func _run(n: int, seed: int, pressure: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var d = Director.new()
	d.rng.seed = seed * 7 + 1
	d.teach = false
	d.unseen = []
	d.reset()
	var rush = RushScript.new()
	rush.rng.seed = seed * 13 + 5
	rush.reset()
	var line := ""
	var pending := 0
	var pattern_due := 0
	var pattern_kind := 0
	var pattern_armed := false
	var gust := 0
	var energy := 0
	var saved := false
	var combo := 0
	var near := 0
	var breather := 0
	var flying := false
	var cur := ""  # the event this skip's hop carries
	var first := -1
	var last_event := 0
	var quiet := 0
	var fly30 := 0
	var fly60 := 0
	var gauges := []
	var since := 0  # events since the last landing of a flight (or the throw)
	var waits := []
	var landed_at := -1  # skip a flight landed on, until the next event
	for skips in range(1, n + 1):
		# Grade of this landing
		var p := P_NORMAL
		if cur != "":
			p = float(P_EVENT.get(cur, P_NORMAL))
		p -= 0.08 * clampf(float(skips) / 140.0, 0.0, 1.0)
		if flying:
			p = 1.0
		var perfect := rng.randf() < p
		if not perfect and near + 1 >= Main.HEAVY_SINK:
			line += "x"
			break
		var landed_flight := flying
		flying = false
		if landed_flight:
			since = 0
			landed_at = skips
		if perfect:
			combo += 1
			near = 0
			energy += 1
		else:
			combo = 0
			near += 1
			if energy >= Main.ENERGY_SHOW and not saved:
				saved = true
			else:
				energy = 0
				saved = false
		var launch := perfect and energy >= Main.ENERGY_FULL
		# In-run tension as in main.gd _update_tension (usual streak 10)
		var t := clampf(float(combo - 10) / 10.0, 0.0, 1.0)
		if energy >= Main.ENERGY_SHOW:
			t = maxf(t, 0.8 * float(energy - Main.ENERGY_SHOW) / float(Main.ENERGY_FULL - Main.ENERGY_SHOW))
		d.tension = t
		if near == 2:
			d.relax()
		var base := Main.base_hop_time(skips)
		var level := mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		var ch := "."
		cur = ""
		if launch:
			landed_at = -1
			gust = 0
			rush.abort()
			pending = 0
			pattern_due = 0
			pattern_armed = false
			d.advance(skips, base, true, pressure)
			energy = 0
			saved = false
			breather = Main.BREATHER_HOPS
			flying = true
			gauges.append(since)
			if skips <= 30:
				fly30 += 1
			if skips <= 60:
				fly60 += 1
			line += "F"
			continue
		var calm := breather == 0 and near < 2
		var r: Dictionary = rush.step(perfect, near < 2, gust > 0 or breather > 0, skips, 0.0)
		var running := false
		if pending != 0:
			ch = "L" if pending > 0 else "Q"
			cur = "long" if pending > 0 else "quick"
			if pattern_armed:
				pattern_armed = false
				pattern_due = skips + 1
			pending = 0
			running = true
		elif rush.busy():
			ch = "R" if rush.active else ("!" if rush.warn else "r")
			cur = "rush" if rush.active else ""
			running = true
		elif gust > 0:
			gust -= 1
			ch = "W"
			cur = "gust"
			running = true
		elif pattern_due > 0 and skips >= pattern_due:
			pattern_due = 0
			if calm:
				pending = pattern_kind
			running = pending != 0
		var busy := running or pattern_due > 0
		d.advance(skips, base, busy, pressure)
		if landed_flight:
			d.flight_landed()
		d.speed_up(level, base, Main.FLOOR_HOP, busy)
		if not busy:
			var qs := Main.quick_share(Main.base_hop_time(skips + 1))
			var pick: String = d.pick(calm, false, qs, level, {}, pressure)
			match pick:
				"long", "quick":
					pending = 1 if pick == "long" else -1
				"pattern":
					pending = 1
					pattern_armed = true
					pattern_kind = -1 if Main.quick_share(Main.base_hop_time(skips + 3)) > 0.1 else 1
				"gust":
					gust = Main.GUST_HOPS - 1
					ch = "W"
					cur = "gust"
				"rush":
					rush.request()
					ch = "!"
			if pick != "":
				since += 1
				if landed_at > 0:
					waits.append(skips - landed_at)
					landed_at = -1
				if first < 0:
					first = skips
			if pick == "" and ch == "." and d.resting():
				ch = "~"
			if breather > 0 and ch == ".":
				ch = "b"
		if breather > 0:
			breather -= 1
		if ch != "." and ch != "~" and ch != "b":
			quiet = maxi(quiet, skips - 1 - last_event)
			last_event = skips
		line += ch
	quiet = maxi(quiet, line.length() - last_event)
	return {"line": line, "first": first if first > 0 else 999, "quiet": quiet, "fly30": fly30, "fly60": fly60, "gauges": gauges, "waits": waits}
