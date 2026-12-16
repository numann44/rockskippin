extends SceneTree
## Screenshots of the game over board for its row cases: every gold row plus NEW BEST, the
## same with huge numbers, and a single row. Needs a window (not --headless), throwaway save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_result_board.gd -- --out=/tmp/shots --tag=2340

var out_dir := "user://shots"
var tag := ""
var main: Node
var frames := 0
var cases := [
	{"name": "all_rows", "score": 1727, "skips": 79, "perfects": 64, "flights": 4, "rush_clears": 1, "new_best": true},
	{"name": "all_rows_huge", "score": 99999, "skips": 9999, "perfects": 8888, "flights": 999, "rush_clears": 99, "new_best": true},
	{"name": "one_row", "score": 12, "skips": 3, "perfects": 0, "flights": 0, "rush_clears": 0, "new_best": false},
	{"name": "three_rows", "score": 214, "skips": 34, "perfects": 20, "flights": 0, "rush_clears": 1, "new_best": false},
]
var idx := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		if a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _open(c: Dictionary) -> void:
	main.set("screen", "play")
	main.call("_show_screen", "play")
	main.set("best_score", 1 if c["new_best"] else 999999)
	for k in ["score", "skips", "perfects", "flights", "rush_clears"]:
		main.set(k, c[k])
	main.call("_show_result")


func _process(_delta: float) -> bool:
	frames += 1
	var step := frames - 60
	if step < 0:
		return false
	var phase := step % 90
	if phase == 0:
		if idx >= cases.size():
			return true
		_open(cases[idx])
	elif phase == 30:
		main.call("_finish_result")
	elif phase == 80:
		var name: String = cases[idx]["name"] + ("_" + tag if tag != "" else "")
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
		print("saved ", name)
		idx += 1
	return false
