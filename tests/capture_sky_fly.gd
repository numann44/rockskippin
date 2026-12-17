extends SceneTree
## Saves the frame where a long flight's camera is pulled back the furthest (flight_k at its peak),
## to check the sky for bands / seams on short and tall phones. Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --resolution 540x1200 --script res://tests/capture_sky_fly.gd -- --autoplay --theme=N --out=/tmp/sky [--tag=20x9]

var out_dir := "user://sky"
var tag := ""
var main: Node
var frames := 0
var charged := false
var best_k := -1.0
var best_img: Image
var done_at := -1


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
	if main.state == main.State.FLYING and not charged and main.skips >= 4:
		main.energy = main.ENERGY_FULL - 1
		main.combo = maxi(main.combo, 15)
		charged = true
	if main.flying_long and main.flight_k >= best_k - 0.0001:
		best_k = main.flight_k
		best_img = root.get_viewport().get_texture().get_image()
	if charged and best_img != null and not main.flying_long and done_at < 0:
		done_at = frames
	if done_at >= 0 or frames > 60 * 60:
		if best_img:
			var id := String(main.theme_cfg["id"])
			best_img.save_png("%s/%s_%s.png" % [out_dir, id, tag])
		quit()
		return true
	return false
