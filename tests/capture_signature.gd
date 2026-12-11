extends SceneTree
## Records a run on one map to show its signature event (scripts/signature.gd): the swell rising one
## skip ahead, the phrase and its word. The map's event share is raised for the clip so it comes soon
## and often; the FLY gauge is held back so no long flight cuts it short. Mostly PERFECT, an EARLY or
## LATE now and then. Full frames at half size, every other frame. Needs a window (not --headless):
##   xvfb-run godot --path . --fixed-fps 60 --script res://tests/capture_signature.gd -- --autoplay --theme=2 --out=/tmp/sig

var out_dir := "user://sig"
var main: Node
var frames := 0
var shot := 0
var skips_max := 40


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--skips="):
			skips_max = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(7)
	main.rush.rng.seed = 7
	main.director.rng.seed = 7


func _process(_delta: float) -> bool:
	frames += 1
	if main.director.sig_share > 0.0:
		main.director.sig_share = 0.8
	main.energy = mini(main.energy, 8)
	var sk: int = main.skips
	main.autoplay_early = sk in [6, 19, 31]
	main.autoplay_late = sk in [12, 25]
	if sk >= skips_max:
		main.autoplay = false
	if frames > 6 and frames % 2 == 0:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/f%04d.jpg" % [out_dir, shot], 0.88)
		shot += 1
	if main.sig_first and main.hop_t < 0.02:
		print("sig at skip ", sk)
	return main.state == main.State.SINKING and frames > 60 and shot > 0 and _sunk() or frames > 9000


var _sink_f := 0


func _sunk() -> bool:
	_sink_f += 1
	return _sink_f > 90
