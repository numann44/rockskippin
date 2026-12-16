extends SceneTree
## Every throwable on the menu card, locked (full colour + padlock) and owned, saved as one crop of
## the card each, to check that all pictures sit in one place and the padlock never touches them.
## Never keeps the save it writes. Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_card_locks.gd -- --out=/tmp/locks

var out_dir := "user://shots"
var main: Node
var frames := 0
var step := 0
var all: Array


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 50)
	cf.set_value("diamonds", "count", 3)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
	cf.save("user://save.cfg")
	all = load("res://scripts/throwables.gd").all()
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _show(i: int, locked: bool) -> void:
	var t: Dictionary = all[i]
	var owned: Dictionary = main.get("owned")
	if locked:
		owned.erase(String(t["id"]))
	else:
		owned[String(t["id"])] = true
	main.set("throwable_index", i)
	main.set("thr", t)
	main.call("_refresh_lock")
	var img := main.get("stone_img") as Control
	img.scale = Vector2.ONE
	img.rotation = 0.0
	(main.get("stone_name") as Label).text = String(t["name"])


func _save_card(name: String) -> void:
	var card := main.get("stone_card") as Control
	var r := Rect2i(card.get_global_rect().grow(10))
	var shot := root.get_texture().get_image()
	shot.get_region(r.intersection(Rect2i(Vector2i.ZERO, shot.get_size()))).save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 40 or frames == 60:
		if main.get("missions_root").visible:
			main.get("missions_root").closed.emit()
		if main.get("login_open"):
			main.call("_snooze_login")
	if frames < 90 or frames % 12 != 0:
		return false
	var n := all.size()
	if step < n * 4:
		var i := step / 4
		var locked := (step / 2) % 2 == 0
		if step % 2 == 0:
			_show(i, locked)
		else:
			_save_card("%02d_%s_%s" % [i + 1, all[i]["id"], "locked" if locked else "owned"])
	else:
		for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
		return true
	step += 1
	return false
