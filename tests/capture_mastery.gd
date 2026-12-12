extends SceneTree
## Screenshots of stone mastery: the menu stone card at a middle level and at MASTER, the mastery
## screen for both, and the game over board with a MASTERY line among every other kind of line.
## Needs a window. Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_mastery.gd -- --out=/tmp/mastery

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
	main.set("screen", "title")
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
			main.set("day_override", "2026-12-07")
			main.set("first_game_done", true)
			main.set("owned", {"stone_classic": true, "stone_pebble_small": true, "obj_pancake": true})
			var ms = main.get("missions")
			ms.auto_opened = "2026-12-07"
			var pr = main.get("progress")
			pr.throwable_perfects = {"stone_classic": 1560, "stone_pebble_small": 11700, "obj_pancake": 30}
			pr.mastery_paid = {"stone_classic": 2, "stone_pebble_small": 5}
			main.call("_show_screen", "menu")
			wait = 40
		1:
			_snap("1_menu_level2")
			main.call("_change_throwable", 1)
			wait = 40
		2:
			_snap("2_menu_master")
			main.call("_change_throwable", -1)
			wait = 30
		3:
			main.call("_open_mastery")
			wait = 30
		4:
			_snap("3_screen_level2")
			main.get("mastery_root").call("_step", 1)
			wait = 30
		5:
			_snap("4_screen_master")
			main.get("mastery_root").call("_step", 1)
			wait = 30
		6:
			_snap("5_screen_new")
			main.get("mastery_root").closed.emit()
			# A run that crosses level 3 (2500) with the Classic Stone
			main.get("progress").throwable_perfects["stone_classic"] = 2498
			main.set("autoplay", true)
			main.set("screen", "play")
			main.call("_show_screen", "play")
			main.call("_throw")
			wait = 200
		7:
			main.set("autoplay", false)
			main.set("flights", 2)
			main.set("rush_clears", 1)
			main.call("_show_result")
			wait = 30
		8:
			main.call("_finish_result")
			wait = 50
		9:
			_snap("6_game_over")
			print("paid now: ", main.get("progress").mastery_paid)
			return true
	phase += 1
	return false
