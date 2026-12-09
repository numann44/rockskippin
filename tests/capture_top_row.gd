extends SceneTree
## Screenshots of the top row of the WORLDS and album screens (back button, title, gold) and of the
## arrows going round: right on the last map brings the first again. Needs a window. Never writes
## the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_top_row.gd -- --out=/tmp/top

var out_dir := "user://shots"
var main: Node
var frames := 0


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
	var n: int = main.get("map_cards").size() if frames > 5 else 8
	match frames:
		5:
			main.set("save_disabled", true)
			main.set("gold", 400)
			main.call("_count_gold", 0.01)
		60:
			_snap("1_menu")
			main.call("_open_maps", 0)
		120:
			_snap("2_worlds_first")
			main.call("_map_go", n - 1, true)
		180:
			_snap("3_worlds_last")
			main.call("_map_go", n, true)
		187:
			_snap("4_worlds_wrap_moving")
		240:
			_snap("5_worlds_after_right_on_last")
			main.call("_map_go", -1, true)
		300:
			_snap("6_worlds_after_left_on_first")
			main.call("_close_maps")
			main.call("_open_album")
			main.get("album_root").call("_go", -1)
		360:
			_snap("7_album_left_on_first")
			main.get("album_root").call("_go", 1)
		420:
			_snap("8_album_right_on_last")
			return true
	return false
