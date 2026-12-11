extends SceneTree
## Too-early taps (before the EARLY window, within EARLY_GUARD): the first on a hop is forgiven, a second one dooms
## the stone. Run headless:
##   godot --headless --path . --script res://tests/early_tap_check.gd -- --autoplay
## Phase 1: on 2 hops, one too-early tap then a tap right on touchdown -> PERFECT, no sink.
## Phase 2: two too-early taps on one hop -> doomed (red tint), sinks SPLASH! on landing.
## With -- --autoplay --spam: tapping every 6 frames non-stop -> sinks within a few skips.

var main: Node
var frames := 0
var phase := 1
var fails := 0
var early_taps := 0
var last_skips := 0
var checked := 0
var spam_from := -1
var spam_every := 6
var spam_perfects := 0
var spam_max := 8


func _initialize() -> void:
	if not "--autoplay" in OS.get_cmdline_user_args():
		# Autoplay throws the stone and plays the first skips; without it the run never starts
		print("FAIL: run with -- --autoplay (see the header)")
		print("RESULT: FAIL (1)")
		quit(1)
		return
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(3)
	main.rush.rng.seed = 3
	main.director.rng.seed = 3
	for a in OS.get_cmdline_user_args():
		if a == "--spam":
			phase = 3
		elif a.begins_with("--every="):
			spam_every = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed(int(a.get_slice("=", 1)))
			main.rush.rng.seed = int(a.get_slice("=", 1))
			main.director.rng.seed = int(a.get_slice("=", 1))


func _ok(c: bool, what: String) -> void:
	print(("OK: " if c else "FAIL: ") + what)
	if not c:
		fails += 1


func _process(_delta: float) -> bool:
	if main == null:
		return true
	frames += 1
	if frames > 8000:
		_ok(false, "timed out in phase %d" % phase)
		return _done()
	if phase == 3:
		return _spam()
	if main.skips < 3:
		return false
	main.autoplay = false
	if main.skips != last_skips:
		last_skips = main.skips
		early_taps = 0
	var flying: bool = main.state == main.State.FLYING
	if phase == 1 and not flying:
		_ok(false, "stone sank after one forgiven too-early tap (" + String(main.fail_msg) + ")")
		return _done()
	if phase == 2 and not flying:
		_ok(main.fail_msg == "SPLASH!", "doomed stone sinks SPLASH! on landing")
		return _done()
	if not flying or main.in_contact or main.flying_long:
		return false
	var left: float = (main.hop_time - main.hop_t) / main._judge_scale()
	var early_zone: bool = left < 0.18 and left > main._near_window() + 0.02
	if phase == 1:
		if early_taps == 0 and early_zone:
			main._on_tap(false)
			early_taps = 1
			_ok(main.pending == main.Grade.NONE and main.stone.modulate == Color.WHITE, "first too-early tap does nothing")
		elif early_taps == 1 and left <= 0.018 and main.pending == main.Grade.NONE:
			main._on_tap(false)
			early_taps = 2
			_ok(main.pending == main.Grade.PERFECT, "on-time tap after a forgiven one is still PERFECT")
			checked += 1
			if checked >= 2:
				phase = 2
	elif phase == 2 and early_zone and early_taps < 2 and main.pending == main.Grade.NONE:
		main._on_tap(false)
		early_taps += 1
		if early_taps == 2:
			_ok(main.pending == main.Grade.DOOMED, "second too-early tap dooms the stone")
			_ok(main.stone.modulate.g < 0.8, "doomed stone turns red")
	return false


func _spam() -> bool:
	if spam_from < 0:
		if main.skips >= 3:
			main.autoplay = false
			spam_from = main.skips
		return false
	if main.state == main.State.FLYING:
		if frames % spam_every == 0:
			main._on_tap(false)
			if main.pending == main.Grade.PERFECT:
				spam_perfects += 1
		return false
	if main.state == main.State.SINKING or main.state == main.State.RESULT:
		print("SPAM every %d frames: %d skips, %d PERFECT, %s" % [spam_every, main.skips - spam_from, spam_perfects, main.fail_msg])
		_ok(main.skips - spam_from <= spam_max, "non-stop tapping sank within %d skips" % spam_max)
		return _done()
	return false


func _done() -> bool:
	print("RESULT: %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	return true
