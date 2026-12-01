extends SceneTree
## Saves a screenshot of the title and main menu screens. Needs a window. Run:
##   godot --path . --script res://tests/capture_menu.gd -- --out=/tmp/shots --tag=after

var out_dir := "user://shots"
var tag := "shot"
var main: Node
var frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 90:
		root.get_texture().get_image().save_jpg("%s/%s-menu.jpg" % [out_dir, tag], 0.88)
		print("saved menu")
		return true
	return false
