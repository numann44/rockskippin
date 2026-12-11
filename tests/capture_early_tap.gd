extends SceneTree
## Records a too-early tap mid-hop (the stone is doomed and belly-flops on landing), cropped
## around the stone, from a little before the tap to the result. Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_early_tap.gd -- --autoplay --out=/tmp/early

var out_dir := "user://early_tap"
var main: Node
var frames := 0
var shot := 0
var tapped := -1
const CROP := Vector2i(520, 520)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(5)
	main.rush.rng.seed = 5
	main.director.rng.seed = 5


func _process(_delta: float) -> bool:
	frames += 1
	if main.skips >= 4:
		main.autoplay = false
	if tapped < 0 and main.skips >= 4 and main.state == main.State.FLYING and not main.in_contact:
		var left: float = (main.hop_time - main.hop_t) / main._judge_scale()
		if left < 0.22 and left > main._near_window() + 0.03:
			main._on_tap(false)
			tapped = frames
	if tapped >= 0 and frames >= tapped - 6:
		var img: Image = root.get_viewport().get_texture().get_image()
		var vp := Vector2(img.get_size())
		var sp: Vector2 = main.get_viewport().get_canvas_transform() * main.stone.position
		var c := Vector2(clampf(sp.x, CROP.x / 2, vp.x - CROP.x / 2), clampf(sp.y, CROP.y / 2, vp.y - CROP.y / 2))
		img.get_region(Rect2i(Vector2i(c) - CROP / 2, CROP)).save_jpg("%s/f%04d.jpg" % [out_dir, shot], 0.9)
		shot += 1
	return (tapped >= 0 and frames > tapped + 70) or frames > 3000
