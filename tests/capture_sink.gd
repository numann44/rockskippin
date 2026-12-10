extends SceneTree
## Records the sinking moment on one map, cropped around the spot where the throwable goes under:
## a few PERFECT skips, then no tap so it sinks. Every frame from just before the sink to the result.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_sink.gd -- --autoplay --theme=N --throwable=N --out=/tmp/sink

var out_dir := "user://sink"
var main: Node
var frames := 0
var shot := 0
var sink_frames := 0
var center := Vector2.ZERO
var ring: Array = []
const CROP := Vector2i(600, 600)
const PRE := 8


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
	var img: Image = root.get_viewport().get_texture().get_image()
	if main.state == main.State.SINKING or main.state == main.State.RESULT:
		if sink_frames == 0:
			var vp: Vector2 = Vector2(root.get_viewport().get_texture().get_size())
			var sp: Vector2 = main.get_viewport().get_canvas_transform() * Vector2(main.stone.position.x, main.WATER_Y)
			center = Vector2(clampf(sp.x, CROP.x / 2, vp.x - CROP.x / 2), clampf(sp.y - 60, CROP.y / 2, vp.y - CROP.y / 2))
			for i in ring.size():
				_crop(ring[i]).save_jpg("%s/f%04d.jpg" % [out_dir, shot], 0.9)
				shot += 1
		sink_frames += 1
		_crop(img).save_jpg("%s/f%04d.jpg" % [out_dir, shot], 0.9)
		shot += 1
	else:
		ring.append(img)
		if ring.size() > PRE:
			ring.pop_front()
	return sink_frames > 96 or frames > 3000


func _crop(img: Image) -> Image:
	return img.get_region(Rect2i(Vector2i(center) - CROP / 2, CROP))
