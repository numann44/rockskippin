extends SceneTree
## Regression check for long runs going flat (APK 0.1.17: after the first LONG/QUICK nothing came
## for the rest of the run). Plays many long runs through the event director (scripts/director.gd)
## with the game's event lengths and RUSH rules, for several save states:
## - onboarding run 1 (fresh save), run 2 (what run 1 left unseen) and a finished onboarding,
## - normal play with no record pressure (a map with no record yet),
## - normal play passing the record mid-run (pressure ramps up, then drops to 0),
## - normal play held at full record pressure.
## Fails (exit code 1) if any run goes longer without an event than the director allows, if a type
## stops coming back over a long run, or if onboarding leaves mechanics unseen.
## Run: godot --headless --path . -s tests/event_gap_check.gd -- [--runs=300] [--skips=250]

const Main := preload("res://scripts/main.gd")
const Director := preload("res://scripts/director.gd")
const Skill := preload("res://scripts/skill.gd")
const RushScript := preload("res://scripts/rush.gd")

## Longest quiet stretch allowed (skips with nothing running or announced). Normal play: DEAD_MAX
## plus the skip the forced event is announced on. Onboarding runs have
## the same forced-event safety net once LONG has been shown.
const QUIET_NORMAL := Director.DEAD_MAX + 1
const QUIET_TEACH := QUIET_NORMAL
## In the skips past FLOOR_AT each of these must still come back at least this often per 100 skips
const LATE_MIN := {"W": 1.0, "!": 1.5, "L": 2.0}

var problems: Array = []


func _init() -> void:
	var runs := 300
	var n := 250
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--skips="):
			n = int(a.get_slice("=", 1))
	var cases := [
		["onboarding run 1 (fresh save)", "teach1"],
		["onboarding run 2", "teach2"],
		["normal, map with no record", "flat0"],
		["normal, passing the record mid-run", "pass"],
		["normal, full record pressure", "flat1"],
	]
	for c in cases:
		var worst := 0
		var late := {"W": 0.0, "!": 0.0, "L": 0.0}
		var sample := ""
		for i in runs:
			var r := _run(n, 1000 + i, c[1])
			worst = maxi(worst, int(r["quiet"]))
			for k in late:
				late[k] += float(r["late"][k])
			if i == 0:
				sample = String(r["line"])
		var late_span := float(n - int(Main.FLOOR_AT))
		var per100 := {}
		for k in late:
			per100[k] = 100.0 * late[k] / (runs * late_span)
			if per100[k] < LATE_MIN[k]:
				problems.append("%s: %s only %.2f per 100 skips past skip %d" % [c[0], k, per100[k], int(Main.FLOOR_AT)])
		print("== %s: longest quiet %d | past skip %d per 100 skips: LONG %.1f wind %.1f RUSH %.1f" % [
			c[0], worst, int(Main.FLOOR_AT), per100["L"], per100["W"], per100["!"]])
		for j in range(0, mini(120, sample.length()), 40):
			print("    %3d  %s" % [j + 1, sample.substr(j, 40)])
	if problems.is_empty():
		print("OK: no long run went flat")
		quit(0)
	else:
		for p in problems.slice(0, 20):
			print("PROBLEM ", p)
		print("FAILED: %d problems" % problems.size())
		quit(1)


## Record pressure for this skip in a case ("pass": ramps to full by skip 60, record passed at 80)
func _pressure(mode: String, skips: int) -> float:
	match mode:
		"flat1":
			return 1.0
		"pass":
			if skips < 40:
				return 0.0
			if skips < 80:
				return clampf((skips - 40) / 20.0, 0.0, 1.0)
			return 0.0
	return 0.0


## One run of n skips (always calm: no heavy stone, no flights), mostly PERFECT
func _run(n: int, seed: int, mode: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var d = Director.new()
	d.rng.seed = seed * 7 + 1
	var teach := mode.begins_with("teach")
	d.teach = teach
	d.unseen = Skill.TEACH_ORDER.duplicate() if teach else []
	if mode == "teach2":
		# What a short first run typically leaves: everything from SPEED UP on
		d.unseen = ["speed_up", "pattern", "rush"]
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
	var last_event := 0
	var longest := 0
	var late := {"W": 0, "!": 0, "L": 0}
	for skips in range(1, n + 1):
		var pressure := _pressure(mode, skips)
		var base := Main.base_hop_time(skips)
		var perfect := rng.randf() < 0.85
		var r: Dictionary = rush.step(perfect, true, gust > 0, skips, pressure)
		var ch := "."
		var running := false
		if pending != 0:
			ch = "L" if pending > 0 else "Q"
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
		var level := mini(Main.MAX_LEVEL, 1 + skips / Main.LEVEL_EVERY)
		# The first SPEED UP counts as an event (onboarding sets up a rest for it)
		if d.speed_up(level, base, Main.FLOOR_HOP, busy):
			ch = "S"
		if not busy:
			var qs := Main.quick_share(Main.base_hop_time(skips + 1))
			var pick: String = d.pick(true, false, qs, level, {}, pressure)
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
			if pick == "" and ch == "." and d.resting():
				ch = "~"
			busy = pending != 0 or gust > 0 or rush.busy() or pick == "gust"
		if skips > int(Main.FLOOR_AT) and (ch in late) and (line.is_empty() or line[line.length() - 1] != ch):
			late[ch] += 1
		if busy or (ch != "." and ch != "~"):
			if skips > 1:
				longest = maxi(longest, skips - 1 - last_event)
			last_event = skips
		line += ch
	longest = maxi(longest, n - last_event)
	var limit := QUIET_TEACH if teach else QUIET_NORMAL
	if longest > limit:
		problems.append("%s seed %d: %d skips in a row without any event (limit %d)" % [mode, seed, longest, limit])
	if teach and mode == "teach1" and not d.unseen.is_empty():
		problems.append("%s seed %d: onboarding still has %s unseen after %d skips" % [mode, seed, str(d.unseen), n])
	if teach and mode == "teach2" and "speed_up" in d.unseen:
		problems.append("%s seed %d: the first SPEED UP never came" % [mode, seed])
	return {"line": line, "quiet": longest, "late": late}
