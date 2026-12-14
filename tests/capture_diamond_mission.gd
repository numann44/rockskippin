extends SceneTree
const Missions := preload("res://scripts/missions.gd")
## Screenshots of the DIAMOND mission (the 4th, one-day mission) on the DAILY screen: in progress,
## finished with COLLECT, and the diamonds flying to the counter after the tap. Needs a window.
## Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_diamond_mission.gd -- --out=/tmp/dm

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
	var ms = main.get("missions")
	var scr = main.get("missions_root")
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("day_override", "2026-12-14")
			main.set("first_game_done", true)
			# Today's daily gift is already claimed (its board would cover the screen)
			main.get("dia").login_date = "2026-12-14"
			main.set("owned", {"stone_classic": true, "obj_pancake": true})
			main.set("owned_maps", {"frozen_lake": true})
			ms.done_total = 4
			# A realistic day straight from the engine: an average player's recent runs, then the
			# first day that brings a DIAMOND mission next to a daily of the same kind
			ms.history = []
			for k in 15:
				ms.history.append({"meters": 500 + k * 20, "score": 1100 + k * 40, "perfects": 35 + k, "streak": 12 + k / 2,
					"flights": 1, "rush_clears": 1, "skips": 55 + k * 2, "x5_skips": 6, "clean_start": 4, "creatures": 6})
			ms.salt = 4
			var ctx: Dictionary = main.call("_mission_ctx")
			for d in 200:
				ms.long = {}
				ms.long_wait = 0
				ms.day = ""
				ms.ensure_day("2026-12-14", ctx)
				ms.salt += 1
				var st := String(Missions.long_template(ms.long).get("stat", ""))
				var same := false
				for m in ms.list:
					same = same or String(Missions.template(m)["stat"]) == st
				if same:
					break
			ms.auto_opened = "2026-12-14"
			for m in ms.list:
				m["have"] = int(m["target"]) / 2
			ms.long["have"] = int(ms.long["target"]) / 3
			main.call("_show_screen", "menu")
			main.call("_open_missions")
			wait = 25
		1:
			# Today's gift board, if the menu opened it, closes first
			main.set("login_snoozed", true)
			main.call("_close_login")
			wait = 20
		2:
			_snap("1_diamond_in_progress")
			ms.long["have"] = ms.long["target"]
			ms.long["done"] = true
			scr.refresh()
			wait = 10
		3:
			_snap("2_diamond_collect")
			main.call("_collect_mission", -2, scr._long_collect)
			wait = 8
		4:
			_snap("3_diamonds_flying")
			wait = 50
		5:
			_snap("4_after")
			return true
	phase += 1
	return false
