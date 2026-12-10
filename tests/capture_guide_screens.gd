extends SceneTree
## Screenshots of every step of the first-open guides (WORLDS, MISSIONS, ALBUM, MASTERY) and of the
## menu stages, from a fresh (throwaway) save. Needs a window. Run at several phone sizes:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --resolution 1080x2340 \
##     --script res://tests/capture_guide_screens.gd -- --out=/tmp/shots --tag=2340

var out_dir := "user://shots"
var tag := "shot"
var main: Node
var plan := ["menu_1", "menu_2", "menu_3", "missions", "maps", "album", "mastery"]
var at := -1
var t := 0.0
var shots := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	var script: GDScript = load("res://scripts/main.gd")
	script.set("screen", "menu")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.set("first_game_done", true)


func _process(delta: float) -> bool:
	t += delta
	var g: Control = main.get("guide")
	if g.active:
		if t > 0.8:
			shots += 1
			root.get_texture().get_image().save_jpg("%s/%s-%02d-%s-%d.jpg" % [out_dir, tag, shots, g.get("stage"), g.get("index") + 1], 0.85)
			g.call("tap")
			t = 0.0
		return false
	if t < 1.5:
		return false
	t = 0.0
	at += 1
	if at >= plan.size():
		return true
	var step: String = plan[at]
	if step.begins_with("menu_"):
		main.get("progress").totals["runs"] = int(step.right(1))
		main.call("_show_screen", "menu")
	else:
		main.call("_show_screen", "menu")
		match step:
			"missions": main.call("_open_missions")
			"maps": main.call("_open_maps", 0)
			"album": main.call("_open_album")
			"mastery": main.call("_open_mastery")
	return false
