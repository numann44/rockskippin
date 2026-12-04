extends SceneTree
## Screenshots of the map cards screen: a locked map without enough gold, a locked map the player
## can afford, an owned map, and the moment of unlocking. Needs a window. Never touches the real save
## (it plays with an in-memory copy and throws it away). Run:
##   godot --path . --script res://tests/capture_maps.gd -- --out=/tmp/maps

var out_dir := "user://shots"
var main: Node
var frames := 0
var shots := []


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
	match frames:
		5:
			# Never write the real save from this capture
			main.set("save_disabled", true)
			main.set("gold", 400)
			main.set("map_best", {"lake_morning": 412})
			main.set("best_score", 412)
			main.call("_refresh_menu_best")
			main.call("_count_gold", 0.01)
		60:
			_snap("1_menu")
			main.call("_open_maps", 0)
		120:
			_snap("2_owned_lake")
			main.call("_map_go", 2)
		180:
			_snap("3_locked_not_enough")
			main.call("_map_go", 1)
		240:
			_snap("4_locked_affordable")
			# Mid-swipe look
			main.set("map_drag", -300.0)
			main.call("_layout_maps")
		260:
			_snap("5_mid_swipe")
			main.set("map_drag", 0.0)
			main.call("_layout_maps")
		280:
			main.call("_try_buy_map")
		289:
			_snap("6_unlock_moment")
		340:
			_snap("7_unlocked")
			return true
	return false
