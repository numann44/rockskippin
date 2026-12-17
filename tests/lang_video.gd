extends SceneTree
## Video of the language flow: menu, SETTINGS > LANGUAGE, pick a language from the list, the game
## rebuilds in it, then a few seconds of a run; repeated for a few languages.
##   xvfb-run -s "-screen 0 1080x2600x24" godot --path . --rendering-driver opengl3 --resolution 540x1200 \
##     --fixed-fps 30 --write-movie /tmp/v/lang.avi --script res://tests/lang_video.gd -- --langs=tr,de,ru,ar,ja
## Starts in English with a fresh save of a player some days in; never keeps the save.

var langs := ["tr", "de", "ru", "ar", "ja"]
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--langs="):
			langs = Array(a.get_slice("=", 1).split(","))
	_run()


func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		await process_frame


func _clear_save() -> void:
	for f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _write_save() -> void:
	_clear_save()
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 1200)
	cf.set_value("diamonds", "count", 34)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
	cf.set_value("progress", "throwable_perfects", {"stone_classic": 620})
	cf.set_value("maps", "last", "lake_morning")
	cf.set_value("settings", "throwable", "stone_classic")
	cf.set_value("settings", "lang", "en")
	cf.set_value("missions", "auto_opened", Time.get_date_string_from_system())
	cf.save("user://save.cfg")


func _quiet() -> void:
	if main.get("missions_root").visible:
		main.get("missions_root").closed.emit()
	if main.get("login_open"):
		main.call("_snooze_login")
	if main.get("rate_root").visible:
		main.get("rate_root").close()


func _scene() -> void:
	for i in 6:
		await process_frame
	main = current_scene
	main.get("missions").auto_opened = Time.get_date_string_from_system()
	await _wait(0.3)
	_quiet()


func _run() -> void:
	_write_save()
	Loc.lang = "en"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _scene()
	await _wait(1.5)
	for code in langs:
		if not Loc.reopen_settings:
			main.call("_open_settings", true)
			await _wait(1.0)
		main.call("_open_lang", true)
		await _wait(0.8)
		# Scroll the list to the language, as a finger would
		var sc: ScrollContainer = main.get("lang_scroll")
		var from := sc.scroll_vertical
		var to := maxi(0, int(Loc.index_of(code) * 126.0 - 300.0))
		for i in 24:
			sc.scroll_vertical = int(lerpf(from, to, smoothstep(0.0, 1.0, (i + 1) / 24.0)))
			await process_frame
		await _wait(0.6)
		main.call("_pick_lang", code)
		await _scene()
		# Back on the menu with SETTINGS open, now in the new language
		await _wait(1.2)
		main.call("_open_settings", false)
		Loc.reopen_settings = false
		await _wait(1.5)
		main.call("_show_screen", "play")
		main.set("autoplay", true)
		main.call("_throw")
		await _wait(5.0)
		main.set("autoplay", false)
		# Back to the menu for the next language
		Loc.reopen_settings = false
		reload_current_scene()
		await _scene()
		main.call("_show_screen", "menu")
		await _wait(0.8)
	_clear_save()
	quit(0)
