extends SceneTree
## UI kit checks not in capture_ui_audit.gd: the counter pills with short and long numbers (menu and
## shop), the settings window and the daily gift. Never keeps the save it writes. Run:
##   xvfb-run -s "-screen 0 1080x2400x24" godot --path . --rendering-driver opengl3 --resolution 1080x1920 \
##     --script res://tests/capture_ui_kit_extra.gd -- --out=/tmp/kit

var out_dir := "user://shots"
var main: Node
var frames := 0
const COUNTS := [[0, 0], [34, 1010], [1000, 99999]]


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
	cf.set_value("diamonds", "login_date", "2000-01-01")
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _counts(i: int) -> void:
	main.get("dia_label").text = str(COUNTS[i][0])
	main.get("gold_label").text = str(COUNTS[i][1])


func _process(_delta: float) -> bool:
	frames += 1
	match frames:
		60:
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
			if not main.get("login_open"):
				main.call("_open_login")
		110:
			_snap("20_daily_gift")
			main.call("_snooze_login")
		120, 130:
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
		140:
			_counts(0)
		150:
			_snap("21_counters_0")
			_counts(1)
		160:
			_snap("22_counters_1010")
			_counts(2)
		170:
			_snap("23_counters_99999")
			main.call("_open_settings", true)
		200:
			_snap("24_settings")
			main.call("_open_settings", false)
			main.call("_open_shop")
			_counts(2)
		240:
			_snap("25_shop_99999")
		260:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
