extends SceneTree
## Stills of the SETTINGS window (version + LICENSES link) and the LICENSES window, top and
## scrolled. Needs a window, throwaway save. Run:
##   xvfb-run -s "-screen 0 1080x2400x24" godot --path . --rendering-driver opengl3 --resolution 1080x2400 \
##     --script res://tests/capture_settings_licenses.gd -- --out=/tmp/shots --tag=2400

var out_dir := "user://shots"
var tag := ""
var main: Node
var frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		if a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 3)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	var n := name + ("_" + tag if tag != "" else "")
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, n], 0.9)
	print("saved ", n)


func _process(_delta: float) -> bool:
	frames += 1
	match frames:
		40, 60:
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
			if main.get("login_open"):
				main.call("_snooze_login")
		90:
			main.call("_open_settings", true)
		120:
			_snap("1_settings")
			if main.has_method("_open_licenses"):
				main.call("_open_licenses", true)
		150:
			_snap("2_licenses_top")
			var sc = main.get("licenses_scroll")
			if sc:
				sc.scroll_vertical = 2400
		170:
			_snap("3_licenses_scrolled")
			var sc = main.get("licenses_scroll")
			if sc:
				sc.scroll_vertical = 1000000
		190:
			_snap("4_licenses_end")
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
