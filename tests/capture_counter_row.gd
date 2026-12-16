extends SceneTree
## Screenshots of the top row (title, back button, diamond + gold counter) on the menu, WORLDS,
## DAILY, album and mastery screens, with a given gold and diamond count. Needs a window; never
## writes the real save (a throwaway one is used and removed). Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_counter_row.gd -- --out=/tmp/top --gold=123456 --dia=999

var out_dir := "user://shots"
var gold := 4870
var dia := 14
var main: Node
var frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--gold="):
			gold = int(a.get_slice("=", 1))
		elif a.begins_with("--dia="):
			dia = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	# First-open hints already seen, so every screen shows its title
	cf.set_value("guide", "seen", ["hint_maps", "hint_mastery", "opened_maps", "opened_missions", "opened_album", "opened_mastery"])
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", gold)
	cf.set_value("diamonds", "count", dia)
	cf.set_value("diamonds", "started", true)
	# Today's gift already claimed, so no window covers the screens
	cf.set_value("diamonds", "login_step", 1)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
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
	match frames:
		80:
			main.set("save_disabled", true)
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
		120:
			main.call("_show_screen", "menu")
		150:
			_snap("1_menu")
			main.call("_show_screen", "maps")
		190:
			_snap("2_worlds")
			main.call("_show_screen", "missions")
		230:
			_snap("3_daily")
			main.call("_open_album")
		270:
			_snap("4_album")
			main.call("_show_screen", "mastery")
		310:
			_snap("5_mastery")
		320:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
