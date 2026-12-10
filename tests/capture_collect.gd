extends SceneTree
## Screenshots of collecting mission rewards: the menu with the red mark (rewards waiting), the
## missions screen with COLLECT on finished missions and on the all-3 bonus, the coins on their way
## to the counter, the screen after collecting, and the game over line (GOAL, no gold).
## Needs a window. Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_collect.gd -- --out=/tmp/collect

var out_dir := "user://shots"
var main: Node
var frames := 0
var phase := 0
var wait := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "title")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _process(_delta: float) -> bool:
	frames += 1
	if wait > 0:
		wait -= 1
		return false
	var ms = main.get("missions")
	var scr = main.get("missions_root")
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("day_override", "2026-12-10")
			main.set("gold", 400)
			main.set("shown_gold", 400.0)
			main.get("gold_label").text = "400"
			main.set("first_game_done", true)
			main.set("owned", {"stone_classic": true, "obj_pancake": true})
			main.set("owned_maps", {"frozen_lake": true})
			ms.done_total = 4
			ms.day = "2026-12-10"
			ms.auto_opened = "2026-12-10"
			ms.list = [
				{"tpl": "g_meters", "target": 450, "thr": "", "map": "", "have": 450, "done": true, "paid": false},
				{"tpl": "t_perfects", "target": 40, "thr": "obj_pancake", "map": "", "have": 40, "done": true, "paid": false},
				{"tpl": "m_day_meters", "target": 1900, "thr": "", "map": "frozen_lake", "have": 1900, "done": true, "paid": false},
			]
			main.call("_show_screen", "menu")
			wait = 40
		1:
			_snap("1_menu_rewards_waiting")
			main.call("_open_missions")
			wait = 30
		2:
			_snap("2_collect_buttons")
			main.call("_collect_mission", 0, scr._collects[0])
			wait = 3
		3:
			_snap("3_coins_flying")
			wait = 60
		4:
			_snap("4_after_first_collect")
			main.call("_collect_mission", 1, scr._collects[1])
			main.call("_collect_mission", 2, scr._collects[2])
			wait = 60
		5:
			_snap("5_bonus_left")
			main.call("_collect_mission", -1, scr._bonus_collect)
			wait = 70
		6:
			_snap("6_all_collected")
			scr.closed.emit()
			wait = 30
		7:
			_snap("7_menu_after")
			# A run that finishes a mission: game over says GOAL with no gold
			ms.list[0] = {"tpl": "g_meters", "target": 60, "thr": "", "map": "", "have": 0, "done": false, "paid": false}
			main.set("autoplay", true)
			main.set("screen", "play")
			main.call("_show_screen", "play")
			main.call("_throw")
			ms.start_run(String(main.get("theme_cfg")["id"]), String(main.get("thr")["id"]))
			wait = 220
		8:
			main.set("autoplay", false)
			main.call("_show_result")
			wait = 30
		9:
			main.call("_finish_result")
			wait = 50
		10:
			_snap("8_game_over_goal")
			return true
	phase += 1
	return false
