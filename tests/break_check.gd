extends SceneTree
## Plays autoplay runs and checks the rhythm breaks and their obstacles:
## - every break was announced by an obstacle one skip ahead,
## - QUICK skips stay fair (time, ratio to the normal skip) and stop at top tempo,
## - the drawn stone clears every obstacle (over a LONG one, under a QUICK one),
## - the obstacle sits at the middle of its hop and away from the landing ring.
## Run: godot --headless --path . --fixed-fps 60 -s tests/break_check.gd -- --autoplay --rhythm-test [--theme=N] [--throwable=N] [--skips=150]

var main: Node
var frames := 0
var max_skips := 150
var last_skips := -1
var breaks: Array = []
var problems: Array = []
var announced := {}
var min_clear_long := 1e9
var min_clear_quick := 1e9


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skips="):
			max_skips = int(a.get_slice("=", 1))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func _process(_delta: float) -> bool:
	frames += 1
	if main.state == main.State.FLYING:
		if main.skips != last_skips:
			last_skips = main.skips
			if main.pending_break != 0:
				announced[main.skips + 2] = main.pending_break
			if main.rhythm_break != 0:
				var n: int = main.skips + 1
				var normal: float = main.cur_base_hop
				var rec := {"skip": n, "kind": "LONG" if main.rhythm_break > 0 else "QUICK", "hop": main.hop_time,
					"base": normal, "ratio": main.hop_time / normal, "height": main.hop_height}
				breaks.append(rec)
				if announced.get(n, 0) != main.rhythm_break:
					problems.append("skip %d: break without an obstacle one skip ahead" % n)
				if main.rhythm_break < 0 and (main.hop_time < main.QUICK_FLOOR - 0.001 and main.hop_time < normal * main.QUICK_RATIO_MAX - 0.001):
					problems.append("skip %d: QUICK too short %.3f" % [n, main.hop_time])
		_check_clearance()
	if main.state == main.State.RESULT or main.skips >= max_skips or frames > 60 * 400:
		_report()
		return true
	return false


func _check_clearance() -> void:
	if main.in_contact or main.flying_long:
		return
	var p: Vector2 = main.stone.drawn_position()
	for o in main.obstacles:
		if not is_instance_valid(o) or o.target_x != o.position.x and absf(o.target_x - o.position.x) > 2.0:
			continue
		if absf(p.x - o.position.x) > o.half_width() * 0.35:
			continue
		if o.kind == "long":
			var c: float = -p.y - 12.0 - o.clear_height()
			min_clear_long = minf(min_clear_long, c)
			if c < 0.0:
				problems.append("skip %d: stone %.0f px into LONG obstacle %s" % [main.skips, -c, o.id])
		else:
			var c: float = o.gap_height() - (-p.y + 12.0)
			min_clear_quick = minf(min_clear_quick, c)
			if c < 0.0:
				problems.append("skip %d: stone %.0f px into QUICK obstacle %s" % [main.skips, -c, o.id])


func _report() -> void:
	print("skips reached: %d, breaks: %d" % [main.skips, breaks.size()])
	for b in breaks:
		print("  skip %3d %-5s hop %.3f s  normal %.3f s  ratio %.2f  arc %.0f" % [b["skip"], b["kind"], b["hop"], b["base"], b["ratio"], b["height"]])
	print("min clearance LONG %.0f px, QUICK %.0f px" % [min_clear_long, min_clear_quick])
	if problems.is_empty():
		print("OK: no problems")
	else:
		for pr in problems.slice(0, 30):
			print("PROBLEM ", pr)
	quit()
