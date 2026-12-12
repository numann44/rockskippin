extends SceneTree
## Screenshots of a completed album's gold: the map's page shows +2000 and a COLLECT button (the
## missions' button art), the menu's album button has a mark while it waits, and a tap pays it once
## with the missions' coin flight. Needs a window. Never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_album_set.gd -- --out=/tmp/set

var out_dir := "user://shots"
var main: Node
var frames := 0
var phase := 0
var wait := 0
var gold_before := 0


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


func _tap(at: Vector2) -> void:
	for p in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = at
		ev.pressed = p
		Input.parse_input_event(ev)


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
			album.sets_paid = {}
			album.sets_done = {}
			for e in album.of_map("lake_morning"):
				album.passed(String(e["id"]), 10)
			album.fresh = {}
			main.call("_show_screen", "menu")
			main.call("_refresh_menu_marks")
			phase = 1
			wait = 20
		1:
			_snap("1_menu_mark_waiting")
			main.call("_open_album")
			phase = 2
			wait = 30
		2:
			_snap("2_album_collect")
			gold_before = int(main.get("gold"))
			var c: Control = main.get("album_root").get("_collect")
			if c == null:
				print("FAIL: no COLLECT button")
				quit(1)
				return true
			_tap(c.get_global_rect().get_center())
			phase = 3
			wait = 12
		3:
			_snap("3_collect_coins")
			phase = 4
			wait = 60
		4:
			_snap("4_after_collect")
			var got := int(main.get("gold")) - gold_before
			print("gold +%d, waiting now %s" % [got, album.set_waiting()])
			print("CHECK: ", "OK" if got == 2000 and not album.set_waiting() and main.get("album_root").get("_collect") == null else "FAIL")
			main.call("_show_screen", "menu")
			main.call("_refresh_menu_marks")
			phase = 5
			wait = 20
		5:
			_snap("5_menu_no_mark")
			quit()
	return false
