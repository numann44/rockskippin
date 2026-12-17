extends SceneTree
## Stills of the menu-side screens that other capture scripts do not cover, for the UI style audit:
## the clean menu, HOW TO PLAY, RATE US, the top-up window (UNLOCK without enough gold), pause.
## Needs a window; never keeps the save it writes. Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_ui_audit.gd -- --out=/tmp/audit

var out_dir := "user://shots"
var main: Node
var frames := 0
var _saved_vis := {}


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
		40, 60:
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
			if main.get("login_open"):
				main.call("_snooze_login")
		100:
			_snap("01_menu")
			_saved_vis.clear()
			for n in ["hud_root", "menu_root", "gold_root", "title_root"]:
				_saved_vis[main.get(n)] = main.get(n).visible
				main.get(n).visible = false
			for c in main.get_children():
				if c is CanvasLayer:
					_saved_vis[c] = c.visible
					c.visible = false
		102:
			_snap("00_bg")
			for n in _saved_vis:
				n.visible = _saved_vis[n]
			main.get("howto_root").visible = true
		130:
			_snap("02_howto")
			main.get("howto_root").visible = false
			main.get("rate_root").open()
		180:
			_snap("03_rate")
			main.get("rate_root").close()
		210:
			main.call("_change_throwable", 1)
		240:
			main.call("_change_throwable", 1)
		280:
			_snap("04_stone_locked")
			main.call("_try_buy")
		330:
			_snap("05_topup")
			main.get("topup_root").close()
		360:
			main.call("_change_throwable", -1)
			main.call("_change_throwable", -1)
		380:
			main.call("_open_missions")
		420:
			_snap("07_daily")
			main.get("missions_root").closed.emit()
			main.call("_show_screen", "menu")
		440:
			main.call("_open_mastery")
		480:
			_snap("08_mastery")
			main.get("mastery_root").closed.emit()
			main.call("_show_screen", "menu")
		500:
			main.call("_open_maps", 0)
		540:
			_snap("09_worlds_lake")
			main.call("_map_go", 2)
		580:
			_snap("10_worlds_locked")
			main.call("_show_screen", "menu")
		600:
			main.call("_open_album")
		650:
			_snap("11_album")
			main.get("album_root").call("_open_big", main.get("album").entry("obs_manatee_nap"))
		690:
			_snap("12_album_card")
			main.get("album_root").get("_big").visible = false
			main.get("album_root").closed.emit()
			main.call("_show_screen", "menu")
		720:
			main.call("_open_shop")
		760:
			_snap("13_shop")
			main.get("shop_root").closed.emit()
			main.call("_show_screen", "menu")
		800:
			main.set("save_disabled", true)
			main.call("_show_screen", "play")
			main.call("_throw")
		870:
			main.call("_set_paused", true)
		900:
			_snap("06_pause")
			main.call("_set_paused", false)
		980:
			main.set("first_run", false)
			main.set("score", 1640)
			main.set("best_score", 2400)
			main.call("_sink", "SPLASH!")
			if not main.get("cont_active"):
				# Capture only: the stone may have sunk on its own already; force the offer
				main.get("result_root").visible = false
				main.call("_offer_continue")
		1090:
			# Capture only: show the offer over whatever the run ended in
			main.get("result_root").visible = false
			main.call("_offer_continue")
		1100:
			main.set("cont_left", 4.0)
			main.get("cont_root").modulate.a = 1.0
			_snap("14_continue")
			main.call("_end_continue")
		1260:
			_snap("15_game_over")
		1280:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
	return false
