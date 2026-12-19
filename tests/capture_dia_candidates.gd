extends SceneTree
## Diamond-only stone candidates on the real menu card: each one locked, UNLOCK with the diamond
## and its diamond price (faded: too few diamonds), as the game shows locked stones (full colour,
## small padlock), plus the first one again with enough diamonds.
## Pictures come from --dir (the user's PNGs, <id>.png, no import needed) or else from the art
## folder; a missing picture leaves the card empty. Never keeps the save it writes. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_dia_candidates.gd -- --out=/tmp/dia [--dir=/path/to/pngs] [--price=N, only for a candidate without its own]

const CANDIDATES := [
	{"id": "obj_seashell", "name": "Seashell", "dia": 25},
	{"id": "obj_ninja_star", "name": "Ninja Star", "dia": 50},
	{"id": "obj_shield", "name": "Shield", "dia": 100},
]
const Art := preload("res://scripts/art.gd")

var out_dir := "user://shots"
var src_dir := ""
var price := 150
var main: Node
var frames := 0
var step := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--dir="):
			src_dir = a.get_slice("=", 1)
		elif a.begins_with("--price="):
			price = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 1200)
	cf.set_value("diamonds", "count", 34)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 3)
	cf.set_value("diamonds", "login_date", Time.get_date_string_from_system())
	cf.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _tex(id: String) -> Texture2D:
	if src_dir != "" and FileAccess.file_exists("%s/%s.png" % [src_dir, id]):
		var img := Image.load_from_file("%s/%s.png" % [src_dir, id])
		return ImageTexture.create_from_image(img)
	return Art.tex(id)


## Puts a candidate on the menu card the way _change_throwable does, without its flight look
func _show(c: Dictionary) -> void:
	var t := {"id": c["id"], "price": 0, "dia": int(c.get("dia", price)), "name": c["name"], "rx": 22.0, "ry": 9.5,
		"color": Color("#8d929c"), "detail": Color("#c4c8cf"), "wobble": 0.1}
	main.set("thr", t)
	main.call("_refresh_lock")
	# After _refresh_lock, which sets the art-folder look
	(main.get("stone_img") as TextureRect).texture = _tex(c["id"])
	(main.get("stone_img") as Control).scale = Vector2.ONE
	(main.get("stone_img") as Control).rotation = 0.0
	(main.get("stone_name") as Label).text = c["name"]


func _save_shot(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 40 or frames == 60:
		if main.get("missions_root").visible:
			main.get("missions_root").closed.emit()
		if main.get("login_open"):
			main.call("_snooze_login")
	if frames < 90 or frames % 20 != 0:
		return false
	var n := CANDIDATES.size()
	if step < n * 2:
		var c: Dictionary = CANDIDATES[step / 2]
		if step % 2 == 0:
			_show(c)
		else:
			_save_shot("%d_%s" % [step / 2 + 1, c["id"]])
	elif step == n * 2:
		main.get("dia").count = 120
		(main.get("dia_label") as Label).text = "120"
		_show(CANDIDATES[0])
	elif step == n * 2 + 1:
		_save_shot("0_enough_diamonds")
	else:
		for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
		return true
	step += 1
	return false
