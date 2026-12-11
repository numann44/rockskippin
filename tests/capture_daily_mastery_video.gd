extends SceneTree
## A video of the restyled DAILY screen (pack 31 cards and bars, a HARD mission, collecting a
## finished one) and the stepping-stone mastery screen (mastery ui v2: picking looks, switching
## stones). Godot's movie writer at a fixed 30 fps. Needs a window. Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --fixed-fps 30 --write-movie /tmp/v/daily_mastery.avi --script res://tests/capture_daily_mastery_video.gd -- --out=/tmp/v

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


func _tap_step(n: int) -> void:
	var ms = main.get("mastery_root")
	var stops: Control = ms.get("_stops")
	var r: Rect2 = ms.call("_step_hit", n)
	ms.call("_pick_at", stops.get_global_transform() * r.get_center())


func _process(_delta: float) -> bool:
	frames += 1
	if wait > 0:
		wait -= 1
		return false
	var ms = main.get("missions")
	var scr = main.get("missions_root")
	var pr = main.get("progress")
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("day_override", "2026-12-11")
			main.set("gold", 400)
			main.set("shown_gold", 400.0)
			main.get("gold_label").text = "400"
			main.set("first_game_done", true)
			main.set("owned", {"stone_classic": true, "stone_pebble_small": true, "obj_pancake": true})
			main.set("owned_maps", {"frozen_lake": true})
			pr.throwable_perfects = {"stone_classic": 612, "stone_pebble_small": 2140, "obj_pancake": 30}
			pr.mastery_paid = {"stone_classic": 3, "stone_pebble_small": 5}
			pr.mastery_look = {}
			ms.done_total = 4
			ms.day = "2026-12-11"
			ms.auto_opened = "2026-12-11"
			ms.list = [
				{"tpl": "g_meters", "target": 4500, "thr": "", "map": "", "have": 2700, "done": false, "paid": false},
				{"tpl": "t_perfects", "target": 60, "thr": "obj_pancake", "map": "", "have": 22, "done": false, "paid": false, "hard": true},
				{"tpl": "m_day_meters", "target": 1900, "thr": "", "map": "frozen_lake", "have": 1900, "done": true, "paid": false},
			]
			main.call("_show_screen", "menu")
			wait = 30
		1:
			main.call("_open_missions")
			wait = 60
		2:
			_snap("1_daily")
			main.call("_collect_mission", 2, scr._collects[2])
			wait = 70
		3:
			_snap("2_daily_collected")
			scr.closed.emit()
			wait = 25
		4:
			main.call("_open_mastery")
			wait = 50
		5:
			_snap("3_mastery_classic")
			_tap_step(1)
			wait = 35
		6:
			_tap_step(0)
			wait = 35
		7:
			_tap_step(3)
			wait = 40
		8:
			main.get("mastery_root").call("_step", 1)
			wait = 50
		9:
			_snap("4_mastery_pebble_master")
			_tap_step(2)
			wait = 45
		10:
			_snap("5_mastery_pebble_picked_2")
			_tap_step(5)
			wait = 45
		11:
			main.get("mastery_root").closed.emit()
			wait = 40
		12:
			quit()
	phase += 1
	return false
