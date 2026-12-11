extends SceneTree
## Screenshots of all 8 map cards on the WORLDS screen, to check each map's icon + word on the
## picture's lower edge. Needs a window. Never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_map_tags.gd -- --out=/tmp/tags

var out_dir := "user://shots"
var main: Node
var frames := 0
var card := -1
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


func _process(_delta: float) -> bool:
	frames += 1
	if frames < 10:
		return false
	if wait > 0:
		wait -= 1
		return false
	if card == -1:
		main.set("save_disabled", true)
		# Every map owned, so no lock covers the picture
		var own := {}
		for id in ["tropical_beach", "swamp", "frozen_lake", "candy_land", "chocolate_factory", "lava_volcano", "space"]:
			own[id] = true
		main.set("owned_maps", own)
		main.call("_open_maps", 0)
		card = 0
		wait = 50
		return false
	root.get_texture().get_image().save_jpg("%s/card_%d.jpg" % [out_dir, card], 0.9)
	card += 1
	if card >= 8:
		return true
	main.call("_map_go", card)
	wait = 40
	return false
