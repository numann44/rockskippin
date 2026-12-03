extends SceneTree
## Checks the event director (scripts/director.gd) with the game's event lengths and the real RUSH rules:
## prints sample timelines of the first 40 skips and averages over many runs, for a normal player, a
## brand-new player and a player at full record pressure. Also checks the hard rules (first LONG/QUICK,
## longest stretch without events, never the same event twice in a row, calm skips between events).
## Run: godot --headless --path . -s tests/director_sim.gd -- [--runs=3000]
##
## Timeline letters: . normal, L LONG, Q QUICK, W wind, ! RUSH warning, R RUSH, r RUSH breather, ~ rest (slower)

const Main := preload("res://scripts/main.gd")
const Director := preload("res://scripts/director.gd")
const Skill := preload("res://scripts/skill.gd")
const RushScript := preload("res://scripts/rush.gd")

var problems: Array = []


func _init() -> void:
	var runs := 3000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
	for c in [["normal", false, 0.0], ["new player", true, 0.0], ["near record", false, 1.0]]:
		print("== %s" % c[0])
		for s in 4:
			print("  " + _run(40, 100 + s, c[1], c[2])["line"])
		_stats(runs, c[1], c[2])
	if problems.is_empty():
		print("OK: no rule broken")
	else:
		for p in problems.slice(0, 20):
			print("PROBLEM ", p)
	quit()


func _stats(runs: int, newbie: bool, pressure: float) -> void:
	for span in [[0, 40], [60, 140]]:
		var counts := {"L": 0.0, "Q": 0.0, "W": 0.0, "!": 0.0}
		var busy := 0.0
		var first := []
		var dead := []
		for i in runs:
			var r := _run(span[1], i, newbie, pressure)
			var line: String = r["line"].substr(span[0])
			for j in line.length():
				var ch := line[j]
				if ch == "L" or ch == "Q" or ch == "!" or (ch == "W" and (j == 0 or line[j - 1] != "W")):
					counts[ch] += 1.0
				if ch != "." and ch != "~":
					busy += 1.0
			first.append(r["first"])
			dead.append(r["dead"])
		first.sort()
		dead.sort()
		var n := float(runs)
		print("  skips %d-%d: LONG %.1f  QUICK %.1f  wind %.1f  RUSH %.1f  | busy %.0f%%  first L/Q median %d  longest quiet median %d" % [
			span[0] + 1, span[1], counts["L"] / n, counts["Q"] / n, counts["W"] / n, counts["!"] / n,
			100.0 * busy / (n * (span[1] - span[0])), first[runs / 2], dead[runs / 2]])


## One run of n skips (always calm: no heavy stone, no flights), mostly PERFECT
func _run(n: int, seed: int, newbie: bool, pressure: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var d = Director.new()
	d.rng.seed = seed * 7 + 1
	# "new player" = a first onboarding run (every mechanic still to show)
	d.teach = newbie
	d.unseen = Skill.TEACH_ORDER.duplicate() if newbie else []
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
	var first := n + 1
	var last_event := 0
	var longest := 0
	var last_kind := ""
	for skips in range(1, n + 1):
		var base := Main.base_hop_time(skips)
		var perfect := rng.randf() < 0.85
		var r: Dictionary = rush.step(perfect, true, gust > 0, skips, pressure)
		var ch := "."
		var running := false
		if pending != 0:
			ch = "L" if pending > 0 else "Q"
			if first > n:
				first = skips + 1
			if pattern_armed:
				pattern_armed = false
				pattern_due = skips + 1
			pending = 0
			running = true
		elif rush.busy():
			ch = "R" if rush.active else ("!" if rush.warn else "r")
			running = true
		elif gust > 0:
			gust -= 1
			ch = "W"
			running = true
		elif pattern_due > 0 and skips >= pattern_due:
			pattern_due = 0
			pending = pattern_kind
			running = true
		var busy := running or pattern_due > 0
		d.advance(skips, base, busy, pressure)
		if not busy:
			var qs := Main.quick_share(Main.base_hop_time(skips + 1))
			var pick: String = d.pick(true, false, qs, mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY), {}, pressure)
			if pick != "":
				if skips - last_event <= Director.GAP_PRESSED and last_event > 0:
					problems.append("seed %d skip %d: %s too soon after the last event" % [seed, skips, pick])
				if pick == last_kind:
					problems.append("seed %d skip %d: %s twice in a row" % [seed, skips, pick])
				last_kind = pick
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
				"rush":
					rush.request()
					ch = "!"
			if pick == "" and d.resting():
				ch = "~"
			busy = pending != 0 or gust > 0 or rush.busy() or pick == "gust"
		if busy or ch != "." and ch != "~":
			if not newbie:
				longest = maxi(longest, skips - 1 - last_event)
			last_event = skips
		line += ch
	if not newbie:
		longest = maxi(longest, n - last_event)
		if first > 8 and n >= 10:
			problems.append("seed %d: first LONG/QUICK only at skip %d" % [seed, first])
	return {"line": line, "first": first, "dead": longest}
