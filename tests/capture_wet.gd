extends SceneTree
## Records the map's liquid on the throwable (art pack 31): a few skips with the wet rim and drips,
## then no tap so it sinks and the liquid takes it over. The crop follows the throwable.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_wet.gd -- --autoplay --theme=N --throwable=N --out=/tmp/wet
## Optional: --skips=N (skips before it is left to sink, default 6), --look=N (mastery look 1-5)

var out_dir := "user://wet"
var main: Node
var frames := 0
var shot := 0
var sink_frames := 0
var skips_until := 6
var look := 0
const CROP := Vector2i(560, 560)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--skips="):
			skips_until = int(a.get_slice("=", 1))
		elif a.begins_with("--look="):
			look = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(5)
	main.rush.rng.seed = 5
	main.director.rng.seed = 5


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 2 and look > 0:
		var cfg: Dictionary = main.thr
		var art := "%s_m%d" % [String(cfg["id"]), look]
		main.stone.setup(cfg, main.Art.tex(art), main.Art.tex(art + "_spin"), art)
		main._apply_biome_stone()
	if main.skips >= skips_until:
		main.autoplay = false
	var recording: bool = main.skips >= 2 or main.state == main.State.SINKING or main.state == main.State.RESULT
	if recording:
		var img: Image = root.get_viewport().get_texture().get_image()
		var vp: Vector2 = Vector2(root.get_viewport().get_texture().get_size())
		var sp: Vector2 = main.get_viewport().get_canvas_transform() * main.stone.drawn_position()
		var c := Vector2(clampf(sp.x, CROP.x / 2, vp.x - CROP.x / 2), clampf(sp.y - 40, CROP.y / 2, vp.y - CROP.y / 2))
		img.get_region(Rect2i(Vector2i(c) - CROP / 2, CROP)).save_jpg("%s/f%04d.jpg" % [out_dir, shot], 0.9)
		shot += 1
	if main.state == main.State.SINKING or main.state == main.State.RESULT:
		sink_frames += 1
	return sink_frames > 110 or frames > 3000 or shot > 600
