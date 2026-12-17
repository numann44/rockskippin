extends SceneTree
## SHOP prototype: stills and a short video of the flow (menu -> SHOP button -> free diamond ad x3
## -> a diamond pack -> gold bundle BUY? + confirm -> NO ADS -> back). Placeholders only; store and
## ads are stubs. Never writes the real save (a throwaway one is used and removed). Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_shop.gd -- --out=/tmp/shop
##   add --video to save every 2nd frame (30 fps) as frames/NNNNN.jpg for ffmpeg
##   add --currency=try for Turkish lira price strings

var out_dir := "user://shots"
var video := false
var main: Node
var frames := 0
var vframe := 0
var _shop: Control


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
	cf.set_value("gold", "coins", 4870)
	cf.set_value("diamonds", "count", 34)
	cf.set_value("diamonds", "started", true)
	# Today's gift already taken and missions already seen, so the menu stays calm
	var today := Time.get_date_string_from_system()
	cf.set_value("diamonds", "login_step", 3)
	cf.set_value("diamonds", "login_date", today)
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


## A tap on a control (press + release at its centre), as a finger would
func _tap(c: Control) -> void:
	var p := c.get_global_rect().get_center()
	for pressed in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = p
		e.pressed = pressed
		root.push_input(e)


func _close_popups() -> void:
	if main.get("missions_root").visible:
		main.get("missions_root").closed.emit()
	if main.get("login_open"):
		main.call("_snooze_login")


func _btn(id: String) -> Control:
	return (_shop.get("_buttons") as Dictionary)[id]


func _process(_delta: float) -> bool:
	frames += 1
	if video and frames > 60 and frames % 2 == 0:
		root.get_texture().get_image().save_jpg("%s/frames/%05d.jpg" % [out_dir, vframe], 0.88)
		vframe += 1
	match frames:
		40:
			_close_popups()
		60:
			_close_popups()
			_shop = main.get("shop_root")
		90:
			_snap("1_menu")
		110:
			_tap(main.get("btn_shop"))
		150:
			_snap("2_shop")
		180:
			_tap(_shop.get("_free_btn"))
		230:
			_tap(_shop.get("_free_btn"))
		280:
			_tap(_shop.get("_free_btn"))
		340:
			_snap("3_free_used_up")
		370:
			_tap(_btn("dia_200"))
		450:
			_snap("4_pack_bought")
		480:
			_tap(_btn("gold_m"))
		500:
			_snap("5_bundle_confirm")
		540:
			_tap(_btn("gold_m"))
		620:
			_snap("6_bundle_bought")
		650:
			_tap(_btn("gold_l"))
		700:
			_tap(_shop.get("_no_ads_btn"))
		780:
			_snap("7_no_ads_owned")
		820:
			_tap(_shop.get("_back"))
		880:
			_snap("8_back_menu")
		900:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
