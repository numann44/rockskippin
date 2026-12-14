extends SceneTree
## Screenshots of the album rewards: under the page's COMPLETE ALBUM heading the whole map's reward
## (gold + diamonds) and under each rarity heading a progress bar and its reward (the Legendary one
## also pays diamonds), all shown in advance; COLLECT once complete, a tick once collected; the
## menu's album button has a mark while one waits. Needs a window. Never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_album_set.gd -- --out=/tmp/set

var out_dir := "user://shots"
var main: Node
var frames := 0
var phase := 0
var wait := 0
var gold_before := 0
var dia_before := 0
var fails := 0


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


func _collect_btn(tier: String) -> Control:
	for c in main.get("album_root").get("_collects"):
		if String(c[1]) == tier:
			return c[0]
	return null


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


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
			main.set("login_snoozed", true)
			main.get("login_root").visible = false
			album.seen = {}
			album.fresh = {}
			album.sets_paid = {}
			album.sets_done = {}
			album.tiers_paid = {}
			# Everything but one Epic; the Common and Rare rewards already taken
			var last_epic: String = String(album.of_map("lake_morning", "", "epic")[3]["id"])
			for e in album.of_map("lake_morning"):
				if String(e["id"]) != last_epic:
					album.passed(String(e["id"]), 10)
			album.tiers_paid["lake_morning:common"] = true
			album.tiers_paid["lake_morning:rare"] = true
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
			_snap("2_legendary_ready_map_shown")
			gold_before = int(main.get("gold"))
			dia_before = int(main.get("dia").count)
			var b := _collect_btn("legendary")
			_check(b != null, "Legendary COLLECT shown")
			if b:
				_tap(b.get_global_rect().get_center())
			phase = 3
			wait = 12
		3:
			_snap("3_legendary_collect_flight")
			phase = 4
			wait = 60
		4:
			_snap("4_legendary_collected")
			_check(int(main.get("gold")) - gold_before == 1000 and int(main.get("dia").count) - dia_before == 10, "Legendary pays 1000 gold + 10 diamonds")
			# The last Epic found: the whole map is complete
			album.passed(String(album.of_map("lake_morning", "", "epic")[3]["id"]), 10)
			album.fresh = {}
			main.get("album_root").call("refill_keep_scroll")
			phase = 5
			wait = 20
		5:
			_snap("5_map_complete_ready")
			gold_before = int(main.get("gold"))
			dia_before = int(main.get("dia").count)
			var b := _collect_btn("")
			_check(b != null, "COMPLETE ALBUM COLLECT shown")
			if b:
				_tap(b.get_global_rect().get_center())
			phase = 6
			wait = 12
		6:
			_snap("6_map_collect_flight")
			phase = 7
			wait = 60
		7:
			_snap("7_map_collected")
			_check(int(main.get("gold")) - gold_before == 1000 and int(main.get("dia").count) - dia_before == 25, "whole map pays 1000 gold + 25 diamonds")
			print("CHECK: ", "OK" if fails == 0 else "FAIL")
			quit()
	return false
