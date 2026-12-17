extends SceneTree
## Top-up window (placeholder look): UNLOCK on Pancake (2,000) with 1,200 gold -> 800 missing ->
## 20 diamonds -> paid and unlocked; then UNLOCK on Heart Stone (5,000) with too few diamonds ->
## SHOP button -> the shop. Never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_topup.gd -- --out=/tmp/topup [--video]

var out_dir := "user://shots"
var video := false
var main: Node
var frames := 0
var vframe := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a == "--video":
			video = true
	DirAccess.make_dir_recursive_absolute(out_dir + "/frames")
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 1200)
	cf.set_value("diamonds", "count", 34)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 3)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _touch(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = p
		e.pressed = pressed
		root.push_input(e)


func _process(_delta: float) -> bool:
	frames += 1
	if video and frames > 60 and frames % 2 == 0:
		root.get_texture().get_image().save_jpg("%s/frames/%05d.jpg" % [out_dir, vframe], 0.88)
		vframe += 1
	var top: Control = main.get("topup_root")
	match frames:
		40, 60:
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
			if main.get("login_open"):
				main.call("_snooze_login")
		80:
			main.call("_change_throwable", 1)
		100:
			main.call("_change_throwable", 1)
		140:
			_snap("1_pancake_locked")
			_touch(main.get("btn_buy"))
		190:
			_snap("2_topup_800")
		220:
			_touch(top.get("btn_pay"))
		320:
			_snap("3_pancake_unlocked")
		340:
			main.call("_change_throwable", 1)
		380:
			_touch(main.get("btn_buy"))
		430:
			_snap("4_topup_short_of_diamonds")
		460:
			_touch(top.get("btn_shop"))
		520:
			_snap("5_shop")
		560:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
