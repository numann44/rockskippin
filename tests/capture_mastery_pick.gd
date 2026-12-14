extends SceneTree
## Screenshots of the mastery UI art and the look picker: the menu card at a middle level and at
## MASTER, the mastery screen, a tap on an older look (check mark moves, big look changes), the menu
## and a run with that older look, and the pick surviving a save + load. Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_mastery_pick.gd -- --out=/tmp/pick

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


func _tap_stop(n: int) -> void:
	var ms = main.get("mastery_root")
	var stops: Control = ms.get("_stops")
	var r: Rect2 = ms.call("_step_hit", n)
	ms.call("_pick_at", stops.get_global_transform() * r.get_center())


func _process(_delta: float) -> bool:
	frames += 1
	if wait > 0:
		wait -= 1
		return false
	var pr = main.get("progress") if main else null
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("day_override", "2026-12-07")
			main.set("first_game_done", true)
			main.set("owned", {"stone_classic": true, "stone_pebble_small": true, "obj_pancake": true})
			main.get("missions").auto_opened = "2026-12-07"
			# Classic just past level 3, Tiny Pebble at MASTER (numbers follow scripts/mastery.gd)
			var levels: Array = load("res://scripts/mastery.gd").LEVELS
			pr.throwable_perfects = {"stone_classic": int(levels[2]) + 60, "stone_pebble_small": int(levels[4]) + 100, "obj_pancake": 30}
			pr.mastery_paid = {"stone_classic": 3, "stone_pebble_small": 5}
			pr.mastery_look = {}
			main.call("_show_screen", "menu")
			wait = 40
		1:
			_snap("1_menu_level3")
			main.call("_change_throwable", 1)
			wait = 40
		2:
			_snap("2_menu_master")
			main.call("_open_mastery")
			wait = 30
		3:
			_snap("3_screen_master_newest")
			_tap_stop(2)
			wait = 30
		4:
			_snap("4_screen_master_picked_level2")
			_tap_stop(0)
			wait = 30
		5:
			_snap("5_screen_master_picked_base")
			_tap_stop(3)
			wait = 30
		6:
			_snap("6_screen_master_picked_level3")
			main.get("mastery_root").call("_step", -1)
			wait = 30
		7:
			_snap("7_screen_classic_level3")
			# A locked stop does nothing
			_tap_stop(5)
			assert(pr.look_level("stone_classic") == 3)
			_tap_stop(1)
			wait = 30
		8:
			_snap("8_screen_classic_picked_level1")
			main.get("mastery_root").closed.emit()
			wait = 30
		9:
			_snap("9_menu_classic_level1_look")
			var st = main.get("stone")
			print("stone art: ", st.art_id)
			assert(st.art_id == "stone_pebble_small_m3")
			# Save and load keep the pick
			var cf := ConfigFile.new()
			pr.save_to(cf)
			pr.mastery_look = {}
			pr.load_from(cf)
			assert(pr.look_level("stone_classic") == 1)
			assert(pr.look_level("stone_pebble_small") == 3)
			# Reaching a new level clears the pick
			var sum := {"throwable": "stone_classic", "perfects": int(load("res://scripts/mastery.gd").LEVELS[3]), "map": "lake", "score": 10}
			pr.call("end_run", sum, true) if pr.has_method("end_run") else null
			print("after level up: ", pr.look_level("stone_classic"), " picks ", pr.mastery_look)
			print("ALL OK")
			quit()
	phase += 1
	return false
