extends SceneTree
## Screens changed by real ads and purchases: SETTINGS with PRIVACY (and AD CHOICES where the
## consent SDK requires it: --privacy-options), the SHOP and CONTINUE? while no ad / no store is
## reachable (--ads-offline --store-offline). Never keeps the save it writes. Run:
##   xvfb-run -s "-screen 0 1080x2400x24" godot --path . --rendering-driver opengl3 --resolution 1080x1920 \
##     --script res://tests/capture_privacy_ads.gd -- --out=/tmp/shots --tag=short [--privacy-options --ads-offline --store-offline]

var out_dir := "user://shots"
var tag := "x"
var main: Node
var frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2000)
	cf.set_value("gold", "coins", 1200)
	cf.set_value("diamonds", "count", 34)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_date", "2999-01-01")
	cf.set_value("missions", "auto_date", "2999-01-01")
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	main.set("day_override", "2999-01-01")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out_dir, tag, name], 0.9)
	print("saved ", name)


func _process(_delta: float) -> bool:
	frames += 1
	match frames:
		60, 70:
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
			if main.get("login_open"):
				main.call("_snooze_login")
		90:
			main.call("_open_settings", true)
		130:
			_snap("1_settings")
			main.call("_open_settings", false)
			main.call("_open_shop")
		180:
			_snap("2_shop")
			main.get("shop_root").closed.emit()
		200:
			main.call("_show_screen", "play")
			main.call("_throw")
			main.set("score", 1500)
			main.call("_sink", "SPLASH!")
		320:
			_snap("3_continue")
		340:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
