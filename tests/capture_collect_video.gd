extends SceneTree
## A video of collecting mission rewards (Godot's movie writer, fixed 30 fps): the menu with the
## red mark, the missions screen opening, then COLLECT on each finished mission and on the all-3
## bonus, coins flying to the counter. Also one still with a mission still in progress.
## Needs a window. Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --fixed-fps 30 --write-movie /tmp/v/collect.avi --script res://tests/capture_collect_video.gd -- --out=/tmp/v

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
				{"tpl": "t_perfects", "target": 40, "thr": "obj_pancake", "map": "", "have": 26, "done": false, "paid": false},
				{"tpl": "m_day_meters", "target": 1900, "thr": "", "map": "frozen_lake", "have": 1900, "done": true, "paid": false},
			]
			main.call("_show_screen", "menu")
			main.call("_open_missions")
			wait = 20
		1:
			_snap("still_in_progress")
			scr.closed.emit()
			ms.list[1]["have"] = 40
			ms.list[1]["done"] = true
			main.call("_refresh_menu_marks")
			wait = 30
		2:
			main.call("_open_missions")
			wait = 45
		3:
			main.call("_collect_mission", 0, scr._collects[0])
			wait = 45
		4:
			main.call("_collect_mission", 1, scr._collects[1])
			wait = 45
		5:
			main.call("_collect_mission", 2, scr._collects[2])
			wait = 50
		6:
			main.call("_collect_mission", -1, scr._bonus_collect)
			wait = 75
		7:
			scr.closed.emit()
			wait = 40
		8:
			return true
	phase += 1
	return false
