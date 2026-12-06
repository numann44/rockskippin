extends SceneTree
## Screenshots of the creature album: the menu with the album button, an album page (top and
## scrolled), a big card, the in-run NEW! moment and the game over board with the NEW line.
## Needs a window. Never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_album.gd -- --out=/tmp/album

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
			# A player who found part of Morning Lake: every existing creature but a few
			var album = main.get("album")
			album.seen = {}
			var i := 0
			for e in album.of_map("lake_morning"):
				if album.has_art(String(e["id"])) and i % 4 != 3:
					album.seen[e["id"]] = 1 + (i * 7) % 23
				i += 1
			for id in ["obs_lake_elder", "obs_sunrise_koi", "obs_kappa", "obs_acorn_airship"]:
				if album.has_art(id):
					album.seen[id] = 2
			main.call("_show_screen", "menu")
			wait = 40
		1:
			_snap("1_menu")
			main.call("_open_album")
			wait = 40
		2:
			_snap("2_album_page")
			var scr: ScrollContainer = main.get("album_root").get("_scroll")
			scr.scroll_vertical = 900
			wait = 20
		3:
			_snap("3_album_scrolled")
			var ar = main.get("album_root")
			ar.call("_open_big", main.get("album").entry("obs_lake_elder" if main.get("album").has_art("obs_lake_elder") else "obs_swan_pair"))
			wait = 40
		4:
			_snap("4_big_card")
			main.get("album_root").get("_big").visible = false
			main.get("album_root").call("_go", 1)
			wait = 30
		5:
			_snap("5_album_beach_locked")
			# A finished map page shows the set-complete stamp
			for e in main.get("album").of_map("tropical_beach"):
				main.get("album").seen[e["id"]] = 3
			main.get("album_root").call("_fill")
			wait = 20
			phase = 50
			return false
		50:
			_snap("5b_album_complete")
			main.get("album_root").call("_open_big", main.get("album").entry("obs_manatee_nap"))
			wait = 40
			phase = 51
			return false
		51:
			_snap("5c_big_common")
			main.get("album_root").get("_big").visible = false
			phase = 52
			return false
		52:
			phase = 5
			# In-run: a fresh album, autoplay until the first find
			main.get("album").seen = {}
			main.call("_show_screen", "menu")
			main.set("autoplay", true)
			main.set("screen", "play")
			main.call("_show_screen", "play")
			main.call("_throw")
			wait = 5
		6:
			if main.get("album").run_found.is_empty():
				return false
			wait = 16
			phase = 7
			return false
		7:
			_snap("6_in_run_new")
			wait = 400
		8:
			main.call("_show_result")
			wait = 30
		9:
			main.call("_finish_result")
			wait = 50
		10:
			_snap("7_game_over")
			return true
	phase += 1
	return false
