extends SceneTree
## Records frames of an autoplay run around a long flight (the FLY payout ticking in while the stone
## is in the air), then sinks the stone and keeps recording the game over card with its FLY line.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_fly.gd -- --autoplay --out=/tmp/fly [--theme=N]

var out_dir := "user://fly"
var main: Node
var frames := 0
var shot := 0
var scale := 0.5
var charged := false
var landed_at := -1
var sunk := false
var result_at := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(3)
	main.rush.rng.seed = 3
	main.director.rng.seed = 3


func _process(_delta: float) -> bool:
	frames += 1
	var record := false
	if main.state == main.State.FLYING:
		# Charge the FLY meter so the run lifts off after a few skips
		if not charged and main.skips >= 6:
			main.energy = main.ENERGY_FULL - 1
			main.combo = maxi(main.combo, 15)
			charged = true
		record = main.skips >= 5
		if charged and main.flights > 0 and not main.flying_long and landed_at < 0:
			landed_at = frames
		if landed_at >= 0 and frames > landed_at + 70 and not sunk:
			sunk = true
			main._sink("SUNK!")
	if main.state == main.State.SINKING:
		record = true
	if main.state == main.State.RESULT:
		record = true
		if result_at < 0:
			result_at = frames
	if record:
		var img := root.get_viewport().get_texture().get_image()
		img.resize(int(img.get_width() * scale), int(img.get_height() * scale), Image.INTERPOLATE_BILINEAR)
		img.save_jpg("%s/f%05d.jpg" % [out_dir, shot], 0.85)
		shot += 1
	if (result_at >= 0 and frames > result_at + 330) or frames > 60 * 90:
		quit()
		return true
	return false
