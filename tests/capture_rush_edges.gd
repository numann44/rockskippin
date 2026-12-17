extends SceneTree
## Saves a frame of the RUSH screen-edge darkening (event look 8, scripts/event_fx.gd) at full
## strength, to check it for bands / seams on short and tall phones. Needs a window. Run:
##   godot --path . --fixed-fps 60 --resolution 1080x2520 --script res://tests/capture_rush_edges.gd -- --autoplay --theme=N --out=/tmp/rush [--tag=21x9]

var out_dir := "user://rush"
var tag := ""
var main: Node
var frames := 0
var held := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(5)
	main.rush.rng.seed = 5
	main.director.rng.seed = 5


func _process(_delta: float) -> bool:
	frames += 1
	if main.state == main.State.FLYING and main.skips >= 3:
		# Show the RUSH look without its gameplay: only the eased look value is pushed up
		main.rush_vis = 1.0
		held += 1
		if held == 40:
			var id := String(main.theme_cfg["id"])
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, id, tag])
			quit()
			return true
	if frames > 60 * 40:
		quit()
		return true
	return false
