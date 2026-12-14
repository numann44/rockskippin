extends SceneTree
## The mastery screen of every throwable at level 3 (two levels still locked), to check that every
## look sits the same way on its step and clear of the padlocks. Never writes the real save. Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_mastery_all.gd -- --out=/tmp/mall

const Mastery := preload("res://scripts/mastery.gd")

var out_dir := "user://shots"
var main: Node
var frames := 0
var shot := 0
var list: Array


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	list = load("res://scripts/throwables.gd").all()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		main.set("save_disabled", true)
		main.set("first_game_done", true)
		main.set("login_snoozed", true)
		var owned := {}
		var per := {}
		var paid := {}
		for t in list:
			owned[String(t["id"])] = true
			per[String(t["id"])] = int(Mastery.LEVELS[2]) + 5
			paid[String(t["id"])] = 3
		main.set("owned", owned)
		var pr = main.get("progress")
		pr.throwable_perfects = per
		pr.mastery_paid = paid
		pr.mastery_look = {}
		main.call("_show_screen", "menu")
	elif frames == 50:
		if main.get("missions_root").visible:
			main.get("missions_root").closed.emit()
	elif frames >= 80 and (frames - 80) % 40 == 0:
		if shot >= list.size():
			return true
		main.set("throwable_index", shot)
		main.set("thr", list[shot])
		main.call("_open_mastery")
	elif frames >= 80 and (frames - 80) % 40 == 30:
		root.get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [out_dir, shot + 1, list[shot]["id"]], 0.9)
		main.get("mastery_root").closed.emit()
		shot += 1
	return false
