extends SceneTree
## Album pages for every map with every creature found: top, middle and bottom of each page.
## Needs a window. Never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_album_maps.gd -- --out=/tmp/albmaps

var out_dir := "user://shots"
var main: Node
var frames := 0
var step := 0
var wait := 0
var page := 0
const SCROLLS := [0, 950, 1900]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


var shots: Array = []  # [page, scroll index] still to take


func _process(_delta: float) -> bool:
	frames += 1
	if frames < 10:
		return false
	if wait > 0:
		wait -= 1
		return false
	if step == 0:
		main.set("save_disabled", true)
		var album = main.get("album")
		album.seen = {}
		for m in ["lake_morning", "tropical_beach", "swamp", "frozen_lake", "candy_land", "chocolate_factory", "lava_volcano", "space"]:
			for e in album.of_map(m):
				album.seen[e["id"]] = 1
		main.call("_open_album")
		step = 1
		wait = 40
		return false
	var ar = main.get("album_root")
	var scr: ScrollContainer = ar.get("_scroll")
	if step % 2 == 1:
		# set the scroll for the next shot
		var n := (step - 1) / 2
		page = n / SCROLLS.size()
		var k: int = n % SCROLLS.size()
		if page >= 8:
			return true
		if k == 0 and page > 0:
			ar.call("_go", 1)
		scr.scroll_vertical = SCROLLS[k]
		wait = 25 if k == 0 else 8
	else:
		var n2 := (step - 2) / 2
		root.get_texture().get_image().save_jpg("%s/p%d_%d.jpg" % [out_dir, n2 / SCROLLS.size(), n2 % SCROLLS.size()], 0.85)
	step += 1
	return false
