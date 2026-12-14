extends SceneTree
## Screenshots of the mastery screen showing levels not reached yet in full colour with a small
## padlock (and the same without padlocks, for comparison): one throwable early on, one near MASTER,
## one not bought yet. Never writes the real save. Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_mastery_locks.gd -- --out=/tmp/mlocks

const SHOTS := [
	["obj_vinyl", true, "1_vinyl_level1"],
	["obj_pizza_slice", true, "2_pizza_level4"],
	["obj_vinyl", false, "3_vinyl_level1_nolocks"],
	["obj_golden_stone", true, "4_golden_not_bought"],
]

var out_dir := "user://shots"
var main: Node
var frames := 0
var shot := 0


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
	if frames == 10:
		main.set("save_disabled", true)
		main.set("first_game_done", true)
		main.set("owned", {"stone_classic": true, "obj_vinyl": true, "obj_pizza_slice": true})
		var pr = main.get("progress")
		pr.throwable_perfects = {"obj_vinyl": 1400, "obj_pizza_slice": 9800}
		pr.mastery_paid = {"obj_vinyl": 1, "obj_pizza_slice": 4}
		pr.mastery_look = {}
		main.call("_show_screen", "menu")
	elif frames == 50:
		if main.get("missions_root").visible:
			main.get("missions_root").closed.emit()
	elif frames >= 80 and (frames - 80) % 40 == 0:
		if shot >= SHOTS.size():
			return true
		var s: Array = SHOTS[shot]
		var list: Array = load("res://scripts/throwables.gd").all()
		for i in list.size():
			if String(list[i]["id"]) == s[0]:
				main.set("throwable_index", i)
		main.get("mastery_root").set("lock_marks", s[1])
		main.call("_open_mastery")
	elif frames >= 80 and (frames - 80) % 40 == 30:
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, SHOTS[shot][2]], 0.9)
		shot += 1
	return false
