extends SceneTree
## Screenshots of daily missions and rank: the missions screen opening by itself on the first menu
## visit of the day (one mission done, one half way, one new), the screen after a free SWAP, the menu
## with the rank, the in-run GOAL! word and the game over board with GOAL / ALL GOALS / RANK UP lines.
## Needs a window. Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_missions.gd -- --out=/tmp/missions

const Missions := preload("res://scripts/missions.gd")

var out_dir := "user://shots"
var main: Node
var frames := 0
var phase := 0
var wait := 0
var badge_i := 0
var no_badge_done := false
var keep_done := 0
const RANKS := [1, 5, 10, 20, 35, 50, 75, 100]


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


func _set_list(ms) -> void:
	ms.day = "2026-12-07"
	ms.list = [
		{"tpl": "g_meters", "target": 450, "thr": "", "map": "", "have": 450, "done": true, "paid": true},
		{"tpl": "t_perfects", "target": 40, "thr": "obj_pancake", "map": "", "have": 22, "done": false, "paid": false},
		{"tpl": "m_day_meters", "target": 1900, "thr": "", "map": "frozen_lake", "have": 0, "done": false, "paid": false},
	]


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
			main.set("gold", 400)
			main.set("first_game_done", true)
			main.set("owned", {"stone_classic": true, "stone_pebble_small": true, "obj_pancake": true})
			main.set("owned_maps", {"tropical_beach": true, "swamp": true, "frozen_lake": true})
			var ms = main.get("missions")
			ms.done_total = 25
			_set_list(ms)
			ms.auto_opened = "2026-12-06"
			main.get("gold_label").text = "400"
			main.set("shown_gold", 400)
			# First menu visit of the day: the missions open by themselves
			main.call("_show_screen", "menu")
			wait = 40
		1:
			print("screen after menu: ", main.get("screen"))
			_snap("1_auto_open")
			main.call("_try_swap_mission", 2, main.get("missions_root")._swaps[2])
			wait = 30
		2:
			# The 8 rank badges, each with its number (the rank area of the screen, cropped)
			var ms = main.get("missions")
			if badge_i == 0:
				_snap("2_after_free_swap")
				keep_done = ms.done_total
			else:
				var img := root.get_texture().get_image()
				var k := img.get_width() / 1080.0
				var top := (img.get_height() - 1700.0 * k) / 2.0
				img.get_region(Rect2i(int(120 * k), int(top + 160 * k), int(840 * k), int(250 * k))).save_png("%s/badge_%d.png" % [out_dir, badge_i])
			if badge_i < RANKS.size():
				ms.done_total = (RANKS[badge_i] - 1) * Missions.MISSIONS_PER_RANK
				main.get("missions_root").refresh()
				badge_i += 1
				wait = 3
				return false
			ms.done_total = keep_done
			main.get("missions_root").refresh()
			main.get("missions_root").closed.emit()
			wait = 30
		3:
			print("screen after close: ", main.get("screen"), "  auto again: ", main.get("missions").should_auto_open("2026-12-07"))
			if not no_badge_done:
				# Marks: 2 missions still open today, a new creature not looked at in the album (red dot)
				main.get("album").fresh = {"obs_duck": true}
				main.call("_refresh_menu_marks")
				no_badge_done = true
				wait = 3
				return false
			if main.get("album_mark_style") == "dot":
				_snap("3_menu_marks_dot")
				main.set("album_mark_style", "new")
				main.call("_refresh_menu_marks")
				wait = 3
				return false
			_snap("3b_menu_marks_new")
			# In run: a mission close to done, so GOAL! shows early
			var ms = main.get("missions")
			_set_list(ms)
			ms.list[0] = {"tpl": "g_meters", "target": 60, "thr": "", "map": "", "have": 0, "done": false, "paid": false}
			ms.list[1] = {"tpl": "t_perfects", "target": 3, "thr": "stone_classic", "map": "", "have": 0, "done": false, "paid": false}
			ms.list[2]["done"] = true
			ms.done_total = 28
			main.set("autoplay", true)
			main.set("screen", "play")
			main.call("_show_screen", "play")
			main.call("_throw")
			ms.start_run(String(main.get("theme_cfg")["id"]), String(main.get("thr")["id"]))
			wait = 5
		4:
			if main.get("missions").run_done.is_empty():
				return false
			wait = 8
		5:
			_snap("4_in_run_goal")
			wait = 150
		6:
			# Count this one as a real run for the board (the save stays off)
			main.set("autoplay", false)
			# Worst case for the board: every kind of line at once
			main.set("flights", 2)
			main.set("rush_clears", 1)
			main.call("_show_result")
			wait = 30
		7:
			main.call("_finish_result")
			wait = 50
		8:
			_snap("5_game_over")
			return true
	phase += 1
	return false
