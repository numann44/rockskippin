extends SceneTree
## DAILY with the DIAMOND mission (the 4th card, shown once there are Missions.MIN_HISTORY runs):
## unfinished, ready to COLLECT, and collected. Never keeps the save it writes. Run:
##   xvfb-run -s "-screen 0 1080x2400x24" godot --path . --rendering-driver opengl3 --resolution 1080x1920 \
##     --script res://tests/capture_daily_diamond.gd -- --out=/tmp/dd

var out_dir := "user://shots"
var main: Node
var frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 1200)
	cf.set_value("diamonds", "count", 34)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 3)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
	# Eight past runs: enough history for the DIAMOND mission
	var hist := []
	for i in 8:
		hist.append({"meters": 160 + i * 10, "score": 900 + i * 40, "perfects": 9, "streak": 4,
			"flights": 1, "rush_clears": 0, "skips": 22})
	cf.set_value("missions", "history", hist)
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _process(_delta: float) -> bool:
	frames += 1
	var ms = main.get("missions")
	match frames:
		60:
			if not main.get("missions_root").visible:
				main.call("_open_missions")
		110:
			print("long: ", ms.long)
			_snap("30_daily_diamond")
			if not ms.long.is_empty():
				ms.long["have"] = int(ms.long["target"])
				ms.long["done"] = true
			main.get("missions_root").refresh()
		140:
			_snap("31_daily_diamond_collect")
			main.call("_collect_mission", -2, main.get("missions_root").get("_long_collect"))
		220:
			main.get("missions_root").refresh()
			_snap("32_daily_diamond_collected")
		240:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
