extends SceneTree
## Screenshots of the map stars: the menu with the shared BEST, map cards (some stars, none yet,
## all three, locked) with the skips bar, the in-run STAR! word and the game over board with the
## STAR line. Needs a window. Never writes the real save.
##   godot --path . --resolution 1080x2340 --script res://tests/capture_stars.gd -- --out=/tmp/stars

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
	main.set("screen", "menu")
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
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("gold", 400)
			main.set("owned_maps", {"tropical_beach": true, "space": true})
			main.set("map_best", {"lake_morning": 412, "tropical_beach": 0, "space": 3610})
			main.set("overall_best", 3610)
			main.call("_apply_map_records")
			main.get("progress").stars = {"lake_morning": 2, "space": 3}
			main.get("progress").map_skips = {"lake_morning": 8420, "tropical_beach": 640, "space": 21350}
			main.call("_refresh_menu_best")
			wait = 30
			phase = 100
			return false
		100:
			_snap("0_menu_shared_best")
			main.call("_open_maps", 0)
			wait = 50
			phase = 1
			return false
		1:
			_snap("1_lake_two_stars")
			main.call("_map_go", 1)
			wait = 40
		2:
			_snap("2_beach_no_record")
			main.call("_map_go", 2)
			wait = 40
		3:
			_snap("3_swamp_locked")
			main.call("_map_go", 7)
			wait = 40
		4:
			_snap("4_space_all_stars")
			# Back to the menu on Space: the BEST line is the same shared record as on Morning Lake
			main.call("_close_maps")
			wait = 30
			phase = 101
			return false
		101:
			_snap("4b_menu_space_same_best")
			main.call("_open_maps", 0)
			main.call("_map_go", 0)
			wait = 30
			phase = 5
			return false
		5:
			main.call("_close_maps")
			main.get("progress").stars = {}
			main.get("progress").map_skips = {"lake_morning": 992}
			main.set("autoplay", true)
			main.set("screen", "play")
			main.call("_show_screen", "play")
			main.call("_throw")
			wait = 5
		6:
			if main.get("progress").run_new_stars() < 1:
				return false
			wait = 10
		7:
			_snap("5_in_run_star")
			wait = 200
		8:
			main.call("_show_result")
			wait = 30
		9:
			main.call("_finish_result")
			wait = 50
		10:
			_snap("6_game_over")
			return true
	phase += 1
	return false
