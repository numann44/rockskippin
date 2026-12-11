extends SceneTree
## Screenshots of the highest prices on their buttons (Golden Stone on the menu card, Space on the
## map cards), to check the widest numbers fit. Needs a window; never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_prices.gd -- --out=/tmp/prices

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
	match frames:
		5:
			main.set("save_disabled", true)
			main.set("gold", 30000)
			main.call("_count_gold", 0.01)
			main.call("_show_screen", "menu")
		50:
			# The day's missions may have opened by themselves: back to the menu
			if main.get("missions_root").visible:
				main.get("missions_root").closed.emit()
			main.call("_change_throwable", -1)
		110:
			_snap("price_golden_stone")
			main.call("_open_maps", 0)
		150:
			main.call("_map_go", 7)
		210:
			_snap("price_space")
			main.set("gold", 100)
			main.call("_count_gold", 0.01)
			main.call("_map_go", 6)
		270:
			_snap("price_lava_off")
			return true
	return false
