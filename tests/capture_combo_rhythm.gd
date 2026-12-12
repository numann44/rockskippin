extends SceneTree
## Records an all-PERFECT autoplay run through x2 (3 PERFECTs in a row) and x3 (6 in a row), one
## frame per 1/60 real second, and writes the frame numbers of every touchdown to taps.txt, so a
## before/after video can show whether a multiplier step changes the tapping rhythm.
## Needs a window (not --headless). Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_combo_rhythm.gd -- --autoplay --out=/tmp/combo

const SKIPS := 9
var out_dir := "user://combo_rhythm"
var main: Node
var frames := 0
var last_skips := -1
var taps := PackedStringArray()
var end_at := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.adaptive_rng.seed = 99
	main.rush.rng.seed = 7
	main.director.rng.seed = 7
	main.fx_rng.seed = 5


func _process(_delta: float) -> bool:
	frames += 1
	seed(int(main.skips) * 7919 + 17)
	main.autoplay_early = false
	main.autoplay_late = false
	var sk: int = main.skips
	if sk != last_skips:
		last_skips = sk
		if sk >= 1:
			taps.append("%d %d %d" % [frames, sk, int(main.combo)])
		if sk >= SKIPS and end_at < 0:
			end_at = frames + 20
	if frames > 2:
		var img := root.get_viewport().get_texture().get_image()
		img.save_jpg("%s/f%05d.jpg" % [out_dir, frames], 0.85)
	if end_at > 0 and frames >= end_at or frames > 1500:
		var f := FileAccess.open(out_dir + "/taps.txt", FileAccess.WRITE)
		f.store_string("\n".join(taps) + "\n")
		f.close()
		return true
	return false
