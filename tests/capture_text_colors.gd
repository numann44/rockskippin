extends SceneTree
## Saves one in-run frame with every floating word of a run written over the map, in the old or the
## new lettering palette, so the colors can be compared against different backgrounds.
## Needs a window (not --headless). Run once per map and palette:
##   godot --path . --script res://tests/capture_text_colors.gd -- --autoplay --theme=4 --palette=new --out=/tmp/text

var out_dir := "user://text_colors"
var palette := "new"
var main: Node
var flying_frames := 0
var layer: CanvasLayer


## The palette before the recolor (kept here only for the comparison sheet)
func _old_words() -> Array:
	var gold := Color("#ffd166")
	var mint := Color("#b9f6ca")
	var red := Color("#ff8a80")
	var dark: Color = main.TEXT_DARK
	return [
		["PERFECT!", 76, gold, dark], ["EARLY", 76, Color("#8fd3ff"), dark], ["LATE", 76, Color("#ffb86b"), dark],
		["LIFTOFF!", 76, Color("#7ad7ff"), dark], ["SUNK!", 76, red, dark],
		["HEAVY!", 60, red, dark], ["LAST CHANCE!", 60, red, dark], ["SPEED UP!", 60, Color("#ff9f1c"), dark],
		["QUICK!", 60, Color("#c792ff"), dark], ["SAVED!", 60, mint, dark], ["RUSH CLEAR!", 60, mint, dark],
		["NEW BEST!", 60, gold, dark], ["RUSH x2", 52, Color("#ff9f1c"), dark], ["TAILWIND", 52, mint, dark],
		["HEADWIND", 52, gold, dark],
	]


## The palette the game uses now, read from main.gd
func _new_words() -> Array:
	var dark: Color = main.TEXT_DARK
	return [
		["PERFECT!", 76, main.GOLD, dark], ["EARLY", 76, main.EARLY_COLOR, dark], ["LATE", 76, main.LATE_COLOR, dark],
		["LIFTOFF!", 76, main.ENERGY_COLOR, dark], ["SUNK!", 76, main.DANGER_FILL, main.DANGER_RIM],
		["HEAVY!", 60, main.DANGER_FILL, main.DANGER_RIM], ["LAST CHANCE!", 60, main.DANGER_FILL, main.DANGER_RIM],
		["SPEED UP!", 60, main.SPEED_UP_COLOR, dark], ["QUICK!", 60, main.BREAK_COLOR, dark],
		["SAVED!", 60, main.SAVED_COLOR, dark], ["RUSH CLEAR!", 60, main.SAVED_COLOR, dark],
		["NEW BEST!", 60, main.GOLD, dark], ["RUSH x2", 52, main.RUSH_COLOR, dark],
		["TAILWIND", 52, Color("#b9f6ca"), dark], ["HEADWIND", 52, Color("#ffd166"), dark],
	]


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--palette="):
			palette = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(7)


func _put_words() -> void:
	main.hud_root.visible = false
	layer = CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	var words: Array = _old_words() if palette == "old" else _new_words()
	var col_x := [40.0, 560.0]
	var y0 := 250.0
	var step := 205.0
	for i in words.size():
		var w: Array = words[i]
		var l: Label = main._label(int(w[1]), w[2], true, w[3])
		l.text = String(w[0])
		l.size = Vector2(480, 110)
		var col := 0 if i < 8 else 1
		var row := i if i < 8 else i - 8
		l.position = Vector2(col_x[col], y0 + step * row + (100.0 if col == 1 else 0.0))
		layer.add_child(l)


func _process(_delta: float) -> bool:
	if main.state != main.State.FLYING:
		return false
	flying_frames += 1
	if flying_frames == 30:
		_put_words()
	if flying_frames == 34:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%s.png" % [out_dir, String(main.theme_cfg["id"]), palette])
		quit()
		return true
	return false
