extends SceneTree
## Checks pause / resume countdown and the app going to the background:
## - hiding the app (or Android back) during a run pauses it, and the run stays frozen
## - PLAY counts 3, 2, 1 and the run only moves after that, from exactly where it stopped
## - slow motion is not used up while paused
## - a fresh start opens like today; a run cut off in the background pays its gold once
## Uses its own save (run it with a throwaway HOME):
##   HOME=/tmp/life godot --headless --path . --script res://tests/lifecycle_check.gd

const SAVE := "user://save.cfg"

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _open(screen := "menu") -> Node:
	var script: GDScript = load("res://scripts/main.gd")
	script.set("screen", screen)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)
	return main


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	_check(not bool(ProjectSettings.get_setting("application/config/quit_on_go_back", true)), "Android back is handled by the game (engine auto-quit off)")

	var main := await _open("play")
	main._throw()
	await _wait(0.5)
	_check(main.state == main.State.FLYING, "run started")
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(main.paused and main.pause_root.visible, "hiding the app pauses the run")
	var at: Vector2 = main.stone.position
	await _wait(1.0)
	main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await _wait(0.5)
	_check(main.paused and main.pause_root.visible, "coming back shows the pause screen (no auto resume)")
	_check(main.stone.position == at, "run frozen while hidden")

	# Slow motion in progress when pausing is still there after the countdown
	main.slowmo_left = 0.8
	main.slowmo_total = 1.0
	main._resume_run()
	_check(main.counting and not main.pause_root.visible, "PLAY starts the countdown, pause screen gone")
	var digits := {}
	for i in 30:
		await _wait(0.1)
		if is_instance_valid(main.countdown_node) and main.countdown_node.modulate.a > 0.5:
			digits[main.countdown_node.text] = true
		if not main.counting:
			break
		if i % 5 == 0:
			_check(main.stone.position == at, "frozen during countdown (%.1f s)" % (i * 0.1))
	_check(digits.has("3") and digits.has("2") and digits.has("1"), "countdown showed 3, 2, 1 (%s)" % str(digits.keys()))
	_check(not main.paused and not main.counting, "countdown ends in play")
	_check(main.slowmo_left > 0.6, "slow motion kept while paused (%.2f left of 0.8)" % main.slowmo_left)
	await _wait(0.3)
	_check(main.stone.position != at, "run moves again after the countdown")

	# Back during the countdown returns to the pause screen
	main._set_paused(true)
	main._resume_run()
	await _wait(0.8)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_check(main.paused and main.pause_root.visible and not main.counting, "back during countdown: pause screen again")
	_check(not is_instance_valid(main.countdown_node) or main.countdown_node.is_queued_for_deletion(), "countdown digit removed")
	main._go_home()
	await _frames(10)
	main.queue_free()
	await _frames(5)

	# A fresh start (app swiped away or closed by the OS) after any screen or a run: always the menu.
	# A new process starts with the script's static screen at "title"; a played save skips TAP TO START.
	var cf0 := ConfigFile.new()
	cf0.load(SAVE)
	cf0.set_value("progress", "first_game_done", true)
	cf0.save(SAVE)
	for where in ["album", "missions", "maps", "mastery", "run"]:
		main = await _open("menu")
		# Today's missions were already shown, so their once-a-day auto open does not kick in
		main.missions.mark_auto_opened(main._today())
		main._save()
		match where:
			"album": main._open_album()
			"missions": main._open_missions()
			"maps": main._open_maps(0)
			"mastery": main._open_mastery()
			"run":
				main._show_screen("play")
				main._throw()
		await _frames(10)
		main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		main.queue_free()
		await _frames(5)
		main = await _open("title")
		await _frames(5)
		_check(main.screen == "menu" and main.state == main.State.READY, "fresh start after %s: menu (got %s)" % [where, main.screen])
		main.queue_free()
		await _frames(5)

	# Android back on a screen goes back to the menu (on the menu it closes the game, not run here)
	for where in ["album", "missions", "maps", "mastery"]:
		main = await _open("menu")
		match where:
			"album": main._open_album()
			"missions": main._open_missions()
			"maps": main._open_maps(0)
			"mastery": main._open_mastery()
		await _frames(10)
		main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames(3)
		_check(main.screen == "menu", "back on %s: menu (got %s)" % [where, main.screen])
		main.queue_free()
		await _frames(5)

	# Gold of a run cut off in the background is paid once at the next fresh start
	main = await _open("play")
	var gold0: int = main.gold
	main._throw()
	main.skips = 40
	main.perfects = 20
	await _frames(2)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var cf := ConfigFile.new()
	cf.load(SAVE)
	var banked := int(cf.get_value("run_bank", "gold", 0))
	_check(banked > 0, "run gold set aside when hidden (%d)" % banked)
	main.queue_free()
	await _frames(5)
	main = await _open("title")
	_check(main.gold == gold0 + banked, "fresh start pays it (%d -> %d)" % [gold0, main.gold])
	var gold1: int = main.gold
	main.queue_free()
	await _frames(5)
	main = await _open("title")
	_check(main.gold == gold1, "paid only once (%d)" % main.gold)

	# Hidden then back in the same process: nothing banked, the game over pays as usual
	main.queue_free()
	await _frames(5)
	main = await _open("play")
	main._throw()
	main.skips = 40
	await _frames(2)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	cf = ConfigFile.new()
	cf.load(SAVE)
	_check(not cf.has_section("run_bank"), "back in the same process: bank dropped")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	main._set_paused(false)
	main._show_result()
	await _frames(3)
	cf = ConfigFile.new()
	cf.load(SAVE)
	_check(not cf.has_section("run_bank"), "game over after a bank: bank dropped, no double pay")
	var gold2: int = main.gold
	main.queue_free()
	await _frames(5)
	main = await _open("title")
	_check(main.gold == gold2, "next start adds nothing (%d)" % main.gold)

	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
