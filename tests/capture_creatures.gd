extends SceneTree
## Stills of chosen creatures in a real run: each id is forced onto a break (LONG or QUICK from the
## roster) and the frame where the stone passes it is saved as <out>/<id>.jpg. Needs a window. Run:
##   godot --path . --fixed-fps 60 --script res://tests/capture_creatures.gd -- --theme=1 --ids=obs_kappa,obs_robin --out=/tmp/c

const Album := preload("res://scripts/album.gd")

var out_dir := "user://creatures"
var main: Node
var frames := 0
var started := false
var ids: Array = []
var wait_skip := -1
var snap_at := {}
var done := 0
var total := 0
var keep_energy := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a == "--energy":
			keep_energy = true
		elif a.begins_with("--ids="):
			ids = Array(a.get_slice("=", 1).split(","))
	total = ids.size()
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(11)


func _on_reacted(o: Node2D) -> void:
	# A few frames after the reaction starts, so the react pose shows
	snap_at[o.id] = frames + 6


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 5:
		main.set("save_disabled", true)
	if main.state == main.State.FLYING:
		if not started:
			started = true
			main.director.off = true
			wait_skip = 3
		if not keep_energy:
			main.energy = 0
		if not ids.is_empty() and main.skips >= wait_skip and main.pending_break == 0 and main.rhythm_break == 0 and main.force_break == 0:
			var id: String = ids.pop_front()
			main.force_skins = [id]
			main.force_break = 1 if Album.entry(id)["kind"] == "long" else -1
			wait_skip = main.skips + 3
	for o in main.obstacles:
		if is_instance_valid(o) and not o.has_meta("cap"):
			o.set_meta("cap", true)
			o.reacted.connect(_on_reacted)
	for id in snap_at.keys():
		if frames >= snap_at[id]:
			var img := root.get_viewport().get_texture().get_image()
			img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			img.save_jpg("%s/%s.jpg" % [out_dir, id], 0.88)
			snap_at.erase(id)
			done += 1
	if done >= total or frames > 60 * 120 or main.state == main.State.RESULT:
		print("captured %d / %d" % [done, total])
		quit()
		return true
	return false
