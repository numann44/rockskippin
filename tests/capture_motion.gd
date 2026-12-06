extends SceneTree
## Records one throwable's whole motion for review: the throw, a few skips (PERFECT, EARLY, LATE),
## a FLY (lift-off, rise, top, descent, landing), a few skips after it and the sinking.
## Saves a crop that follows the stone on screen, every frame, plus a little label of the phase.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_motion.gd -- --autoplay --throwable=N --out=/tmp/motion/N

const CROP := Vector2i(520, 640)
var out_dir := "user://motion"
var main: Node
var frames := 0
var shot := 0
var charged := false
var landed_skips := -1
var sink_frames := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.rush.rng.seed = 7
	main.director.rng.seed = 7


func _save() -> void:
	var img := root.get_viewport().get_texture().get_image()
	var sp: Vector2 = main.get_viewport().get_canvas_transform() * main.stone.drawn_position()
	var x := clampi(int(sp.x) - CROP.x / 2, 0, img.get_width() - CROP.x)
	var y := clampi(int(sp.y) - CROP.y / 2 - 40, 0, img.get_height() - CROP.y)
	img.get_region(Rect2i(Vector2i(x, y), CROP)).save_jpg("%s/f%05d.jpg" % [out_dir, shot], 0.9)
	shot += 1


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	seed(sk * 7919 + 17)
	# PERFECTs, an EARLY at skip 2 and a LATE at skip 3, FLY from skip 4
	main.autoplay_early = sk == 2
	main.autoplay_late = sk == 3
	if main.state == main.State.FLYING:
		if not charged and sk >= 4:
			main.energy = main.ENERGY_FULL - 1
			main.combo = maxi(main.combo, 15)
			charged = true
		if charged and main.flights > 0 and not main.flying_long and landed_skips < 0:
			landed_skips = sk
		# Two skips after the landing, stop tapping so it sinks
		if landed_skips >= 0 and sk >= landed_skips + 2:
			main.autoplay = false
	if frames > 8 and main.state in [main.State.FLYING, main.State.SINKING]:
		_save()
	if main.state == main.State.SINKING:
		sink_frames += 1
	return sink_frames > 90 or frames > 60 * 60
