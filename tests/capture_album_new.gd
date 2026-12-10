extends SceneTree
## Screenshots of NEW cards in the album: creatures found but not looked at yet get a red border and
## a NEW tag, the page dots of maps with NEW cards turn red, and the album opens scrolled to the
## first NEW card (or on another map's page when the current map has none). Needs a window. Never
## writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_album_new.gd -- --out=/tmp/new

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
	var album = main.get("album")
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("first_game_done", false)
			album.seen = {}
			album.fresh = {}
			var i := 0
			for e in album.of_map("lake_morning"):
				if i % 3 != 2:
					album.seen[e["id"]] = 3
				i += 1
			# Two commons found in the last runs, low on the page, and one on the beach
			var commons: Array = album.of_map("lake_morning", "", "common")
			for k in [6, 10]:
				var id := String(commons[k]["id"])
				album.seen[id] = 1
				album.fresh[id] = true
			var beach: Array = album.of_map("tropical_beach", "", "common")
			for k in [0, 1, 2]:
				album.seen[String(beach[k]["id"])] = 1
			album.fresh[String(beach[1]["id"])] = true
			main.call("_show_screen", "menu")
			main.call("_refresh_menu_marks")
			wait = 40
		1:
			_snap("1_menu_mark")
			main.call("_open_album")
			wait = 5
		2:
			_snap("2_album_opens_top")
			wait = 50
		3:
			_snap("3_album_scrolled_to_new")
			# Leaving the lake page: its NEW cards are seen; the beach still has one
			main.get("album_root").call("_leave_page")
			main.get("album_root").emit_signal("closed")
			wait = 30
		4:
			_snap("4_menu_mark_still_beach")
			main.call("_open_album")
			wait = 60
		5:
			_snap("5_album_opens_on_beach")
			main.get("album_root").call("_leave_page")
			main.get("album_root").emit_signal("closed")
			wait = 30
		6:
			_snap("6_menu_no_mark")
			_scenario(["common:18"])
			wait = 70
		7:
			_snap("7_one_new_in_the_middle")
			_scenario(["rare:4", "rare:5", "rare:6"])
			wait = 70
		8:
			_snap("8_three_close_framed")
			_scenario(["legendary:0", "epic:2", "common:5", "common:12", "common:13", "common:17"])
			wait = 70
		9:
			_snap("9_many_spread_best_stretch")
			return true
	phase += 1
	return false


## Lake page with the given "tier:index" creatures found and NEW, opened from the menu
func _scenario(picks: Array) -> void:
	var album = main.get("album")
	var ar = main.get("album_root")
	ar.call("_leave_page")
	ar.emit_signal("closed")
	album.fresh = {}
	for p in picks:
		var e: Dictionary = album.of_map("lake_morning", "", String(p).get_slice(":", 0))[int(String(p).get_slice(":", 1))]
		album.seen[e["id"]] = 1
		album.fresh[e["id"]] = true
	main.call("_open_album")
