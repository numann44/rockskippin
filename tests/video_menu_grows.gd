extends SceneTree
## Records a new player's first runs with the menu that grows (2026-12-16 draft): TAP TO START, run 1,
## its NEW creature line opens the album (the game over card as a door), back on the menu the ALBUM
## tab arrives; run 2 brings the mastery strip; run 3's LEVEL brings WORLDS; later the stone arrows
## (first stone affordable) and SHOP; the next day DAILY, then the day's gift as before.
## Short captions (not game text) mark the moments. Needs a window. Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --resolution 1080x2340 --fixed-fps 30 \
##     --write-movie /tmp/menu_grows.avi --script res://tests/video_menu_grows.gd -- [--stills=dir]

var main: Node
var ring_layer: CanvasLayer
var caption: Label
var rings: Array = []
var plan: Array = []
var at := 0
var wait_left := 0.0
var tapped_skip := -1
var stills := ""
var stop_at := ""
var shot_n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stills="):
			stills = a.get_slice("=", 1)
		elif a.begins_with("--until="):
			stop_at = a.get_slice("=", 1)
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	ring_layer = CanvasLayer.new()
	ring_layer.layer = 100
	root.add_child(ring_layer)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 44)
	caption.add_theme_color_override("font_color", Color.WHITE)
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	caption.add_theme_constant_override("outline_size", 14)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, 0)
	caption.size = Vector2(1080, 70)
	var cl := CanvasLayer.new()
	cl.layer = 101
	root.add_child(cl)
	cl.add_child(caption)
	_launch()
	plan = [
		["cap", "fresh install"], ["wait", 1.5], ["tap_at", Vector2(540, 1700)],
		["cap", "run 1"], ["run", 9],
		["until_result", 0], ["wait", 1.0], ["tap_at", Vector2(540, 1300)], ["wait", 1.6],
		["shot", "1-first-card"],
		["cap", "tap the NEW line: album opens"], ["wait", 1.2], ["tap_door", "album"], ["wait", 3.5],
		["shot", "2-door-album"],
		["tap_screen", ["album_root", "_back"]],
		["cap", "menu: stone + PLAY, ALBUM arrives"], ["wait", 0.5], ["shot", "3-menu-bare"], ["wait", 1.4],
		["shot", "4-album-flies"], ["wait", 2.2], ["shot", "5-album-arrived"],
		["cap", "run 2"], ["tap", "btn_play"], ["wait", 0.8], ["tap_at", Vector2(540, 1500)], ["run", 7],
		["until_result", 0], ["wait", 1.0], ["tap_at", Vector2(540, 1300)], ["wait", 1.4], ["tap", "btn_home"],
		["cap", "mastery strip fills in"], ["wait", 1.2], ["shot", "6-mastery-fills"], ["wait", 2.3],
		["cap", "run 3"], ["tap", "btn_play"], ["wait", 0.8], ["tap_at", Vector2(540, 1500)], ["run", 12],
		["until_result", 0], ["wait", 1.0], ["tap_at", Vector2(540, 1300)], ["wait", 1.4], ["shot", "7-level-card"],
		["tap", "btn_home"],
		["cap", "LEVEL brings WORLDS"], ["wait", 1.0], ["shot", "8-worlds-flies"], ["wait", 2.6], ["shot", "9-worlds-arrived"],
		["cap", "later: first stone affordable"], ["give_gold", 560], ["revisit", 0], ["wait", 2.6], ["shot", "10-arrows"],
		["cap", "later: 5 runs, SHOP arrives"], ["runs", 5], ["revisit", 0], ["wait", 1.0], ["shot", "11-shop-flies"], ["wait", 2.0],
		["shot", "12-shop-arrived"],
		["cap", "next day: DAILY, then the gift"], ["next_day", 0], ["wait", 1.0], ["shot", "13-daily-flies"],
		["wait", 2.4], ["shot", "14-daily-then-gift"], ["wait", 2.5], ["quit", 0],
	]


func _launch() -> void:
	if main:
		main.queue_free()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("screen", "title")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func _touch(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressed
		ev.position = pos
		Input.parse_input_event(ev)
	_ring(pos)


func _ring(pos: Vector2) -> void:
	var ring := Control.new()
	ring.position = pos
	ring.set_meta("t", 0.0)
	ring.draw.connect(func() -> void:
		var t: float = ring.get_meta("t")
		ring.draw_arc(Vector2.ZERO, 40.0 + 60.0 * t, 0.0, TAU, 48, Color(1, 1, 1, 1.0 - t), 8.0))
	ring_layer.add_child(ring)
	rings.append(ring)


func _center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _shot(name: String) -> void:
	if stills == "":
		return
	DirAccess.make_dir_recursive_absolute(stills)
	var img := root.get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [stills, name], 0.9)


func _process(_delta: float) -> bool:
	var real := 1.0 / 30.0
	for r in rings.duplicate():
		r.set_meta("t", float(r.get_meta("t")) + real * 2.5)
		r.queue_redraw()
		if float(r.get_meta("t")) >= 1.0:
			rings.erase(r)
			r.queue_free()
	if at >= plan.size():
		return true
	var kind: String = plan[at][0]
	var arg = plan[at][1]
	match kind:
		"cap":
			caption.text = String(arg)
			caption.position.y = 12.0
		"wait":
			if wait_left <= 0.0:
				wait_left = float(arg)
			wait_left -= real
			if wait_left > 0.0:
				return false
			wait_left = 0.0
		"shot":
			_shot(String(arg))
			if String(arg) == stop_at:
				return true
		"tap_at":
			_touch(arg)
		"tap":
			_touch(_center(main.get(String(arg))))
		"tap_screen":
			_touch(_center((main.get(String(arg[0])) as Node).get(String(arg[1]))))
		"tap_door":
			for row in (main.get("result_lines") as Node).get_children():
				if String(row.get_meta("door", "")) == String(arg):
					_touch(_center(row))
		"give_gold":
			main.set("gold", int(arg))
			main.call("_save")
		"runs":
			var p = main.get("progress")
			p.totals["runs"] = int(arg)
			main.call("_save")
		"revisit":
			# Back to the menu from a screen (WORLDS and back), as a player would on a later visit
			main.call("_show_screen", "menu")
		"next_day":
			var d: Dictionary = Time.get_date_dict_from_system()
			var t: int = Time.get_unix_time_from_datetime_dict(d) + 86400 + 3600
			var nd: Dictionary = Time.get_date_dict_from_unix_time(t)
			main.call("_save")
			_launch()
			main.set("day_override", "%04d-%02d-%02d" % [nd["year"], nd["month"], nd["day"]])
			main.call("_show_screen", "menu")
		"run":
			var st := int(main.get("state"))
			if st == 3:
				pass
			elif st != 1 or int(main.get("skips")) >= int(arg):
				if st == 1:
					return false
			else:
				var sk := int(main.get("skips"))
				if sk != tapped_skip and float(main.call("_time_to_touchdown")) <= real * 0.5 * Engine.time_scale and int(main.get("pending")) == 0:
					tapped_skip = sk
					main.call("_on_tap", false)
					_ring(Vector2(540, 1500))
				return false
		"until_result":
			if int(main.get("state")) != 3:
				return false
		"quit":
			return true
	at += 1
	return false
