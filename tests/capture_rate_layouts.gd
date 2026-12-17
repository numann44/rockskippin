extends SceneTree
## Stills + a short video of the three RATE US card layouts to choose from (1 MASCOT, 2 STARS,
## 3 SHEET), each opened over the menu. Needs a window; never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --fixed-fps 30 --write-movie /tmp/rl/layouts.avi --script res://tests/capture_rate_layouts.gd -- --out=/tmp/rl

const MissionsScript := preload("res://scripts/missions.gd")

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
	cf.set_value("gold", "coins", 1870)
	cf.set_value("diamonds", "count", 14)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 2)
	cf.set_value("diamonds", "login_date", MissionsScript.today())
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _show(n: int) -> void:
	var card: Control = main.get("rate_root")
	card.visible = false
	card.set("layout", n)
	card.call("build")
	card.call("open")


func _process(_delta: float) -> bool:
	frames += 1
	match frames:
		20, 25, 30:
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
		40:
			_show(1)
		90:
			_snap("layout_1_mascot")
		110:
			_show(2)
		160:
			_snap("layout_2_stars")
		180:
			_show(3)
		230:
			_snap("layout_3_sheet")
		250:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
