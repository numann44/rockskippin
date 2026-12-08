extends SceneTree
## Records a FLY up close to review how the throwable's tilt and pose pictures flow from the
## lift-off over the top to the landing and the skips after it (scripts/stone.gd, _pose_mix).
## Saves a crop that follows the stone, every frame. Needs a window (not --headless). Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 --fixed-fps 60 --script res://tests/capture_pose_flow.gd -- --autoplay \
##       --throwable=N --level=0..5 --out=/tmp/pose/N

const Throwables := preload("res://scripts/throwables.gd")
const Mastery := preload("res://scripts/mastery.gd")
const CROP := Vector2i(560, 560)
var out_dir := "user://pose"
var main: Node
var frames := 0
var shot := 0
var charged := false
var landed_skips := -1
var level := 0
var cfg: Dictionary


func _initialize() -> void:
	var idx := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--level="):
			level = int(a.get_slice("=", 1))
		elif a.begins_with("--throwable="):
			idx = int(a.get_slice("=", 1)) - 1
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.rush.rng.seed = 7
	main.director.rng.seed = 7
	cfg = Throwables.all()[idx]


func _save() -> void:
	var img := root.get_viewport().get_texture().get_image()
	var sp: Vector2 = main.get_viewport().get_canvas_transform() * main.stone.drawn_position()
	var x := clampi(int(sp.x) - CROP.x / 2, 0, img.get_width() - CROP.x)
	var y := clampi(int(sp.y) - CROP.y / 2, 0, img.get_height() - CROP.y)
	img.get_region(Rect2i(Vector2i(x, y), CROP)).save_jpg("%s/f%05d.jpg" % [out_dir, shot], 0.92)
	shot += 1


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		# The look of the asked mastery level (0 = the base look)
		var tid := String(cfg["id"])
		var pr = main.get("progress")
		pr.throwable_perfects[tid] = 0 if level == 0 else int(Mastery.LEVELS[level - 1]) + 5
		pr.mastery_paid[tid] = level
		main.call("_setup_look", main.stone, cfg)
	var sk: int = main.skips
	seed(sk * 7919 + 17)
	if main.state == main.State.FLYING and not charged and sk >= 2:
		main.energy = main.ENERGY_FULL - 1
		main.combo = maxi(main.combo, 15)
		charged = true
	# From the skip before the lift-off to two skips after the landing
	if charged and main.state == main.State.FLYING:
		_save()
	if charged and main.flights > 0 and not main.flying_long and landed_skips < 0:
		landed_skips = sk
	return (landed_skips >= 0 and sk >= landed_skips + 3) or frames > 60 * 60
