extends SceneTree
## Screenshots of the diamond screens with placeholders: the counters on the menu, the daily login
## window (day 3 of the cycle), the CONTINUE? moment after a sink, the game over card with x2 and
## a diamond line (a legendary find), the same card after x2, and the 3-2-1 after a revive.
## Needs a window; never writes the real save (a throwaway one is used and removed). Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_diamonds.gd -- --out=/tmp/dia

var out_dir := "user://shots"
var main: Node
var frames := 0
const AlbumScript := preload("res://scripts/album.gd")


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	# A played save, two login days already claimed (yesterday was day 2)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 4870)
	cf.set_value("diamonds", "count", 14)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 2)
	cf.set_value("diamonds", "login_date", "2000-01-01")
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _legendary() -> String:
	for e in AlbumScript.of_map("lake_morning", "", "legendary"):
		return String(e["id"])
	return ""


func _process(_delta: float) -> bool:
	frames += 1
	match frames:
		90:
			_snap("2_login_day3")
		100:
			main.call("_claim_login")
		106:
			_snap("3_login_claimed")
		200:
			# The login closed and the missions opened: back to the menu for the counters
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
		240:
			_snap("1_menu_counters")
			main.set("save_disabled", true)
			main.call("_show_screen", "play")
			main.call("_throw")
		300:
			main.set("score", 1640)
			main.set("best_score", 2400)
			main.call("_sink", "SPLASH!")
		420:
			_snap("4_continue")
		430:
			main.call("_continue_with", "dia")
		445:
			_snap("5_revive_countdown")
			print("stone ", main.get("stone").position, " cam ", main.get("cam").position, " vis ", main.get("stone").visible, " water ", main.WATER_Y)
		560:
			main.set("score", 1910)
			main.set("revived", true)
			var id := _legendary()
			main.get("album").run_found = [id] if id != "" else []
			main.call("_sink", "SPLASH!")
		700:
			main.call("_finish_result")
		730:
			_snap("6_game_over_x2")
			main.call("_use_x2")
		800:
			_snap("7_game_over_after_x2")
		810:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
