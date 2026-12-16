extends SceneTree
## Menu taps with a real finger: every press and release goes through the viewport
## (Viewport.push_input), so _input and _unhandled_input run in the same order as on a phone.
## Each tap is press -> a few small ScreenDrag moves (finger jitter, up to ~9 px) -> release.
## Checks:
## - a tap on the MISSIONS button opens the missions screen and it STAYS open (the release of that
##   same tap used to land on the missions BACK button, which sits in the same corner, and closed it)
## - a tap on the stone card opens mastery and it stays open; ALBUM and WORLDS open and stay open
## - a fresh tap on BACK still closes each screen
## - the auto-open on a new day: the screen stays open after the release of the tap that led to it
##   godot --headless --path . -s tests/menu_tap_check.gd

var main: Node
var frames := 0
var fails := 0
var step := 0
var wait := 0
var jitter := [Vector2(3, -2), Vector2(-4, 5), Vector2(6, 2), Vector2(-2, -7)]


func _initialize() -> void:
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


## Canvas position (what get_global_rect gives) to window position (what a touch carries)
func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(pos: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = pressed
	t.position = _win(pos)
	root.push_input(t)


func _drag(from: Vector2, to: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = _win(to)
	d.relative = _win(to) - _win(from)
	root.push_input(d)


## A finger tap: down, a little wobble, up a few pixels away from where it went down
func _finger_tap(c: Control) -> void:
	var p: Vector2 = c.get_global_rect().get_center()
	_touch(p, true)
	var at := p
	for j in jitter:
		_drag(at, p + j)
		at = p + j
	_touch(at, false)


func _screen() -> String:
	return String(main.get("screen"))


func _process(_delta: float) -> bool:
	frames += 1
	if wait > 0:
		wait -= 1
		return false
	match step:
		0:
			if frames < 20:
				return false
			# This check walks the whole menu: show every part at once (a fresh save starts with few)
			(main.get("guide_seen") as Dictionary).erase("staged")
			main.call("_show_screen", "menu")
			# The menu may open the missions by itself on a new day: close that first
			if _screen() == "missions":
				main.get("missions_root").emit_signal("closed")
		1:
			_check(_screen() == "menu", "menu is up")
			_finger_tap(main.get("btn_missions"))
		2:
			_check(_screen() == "missions", "MISSIONS button tap opens the missions and they stay open")
			_finger_tap(main.get("missions_root").get("_back"))
		3:
			_check(_screen() == "menu", "BACK on the missions closes them")
			# The rank badge on the button's corner (if shown) opens them too
			var rb: Control = main.get("missions_mark")
			_finger_tap(rb if rb.visible else main.get("btn_missions"))
		4:
			_check(_screen() == "missions", "tap on the rank opens the missions and they stay open")
			_finger_tap(main.get("missions_root").get("_back"))
		5:
			_check(_screen() == "menu", "back on the menu")
			_finger_tap(main.get("stone_card"))
		6:
			_check(_screen() == "mastery", "stone card tap opens mastery and it stays open")
			_finger_tap(main.get("mastery_root").get("_back"))
		7:
			_check(_screen() == "menu", "BACK on mastery closes it")
			_finger_tap(main.get("btn_album"))
		8:
			_check(_screen() == "album", "ALBUM tap opens the album and it stays open")
			_finger_tap(main.get("album_root").get("_back"))
		9:
			_check(_screen() == "menu", "BACK on the album closes it")
			_finger_tap(main.get("btn_maps"))
		10:
			_check(_screen() == "maps", "WORLDS tap opens the worlds and they stay open")
			main.call("_close_maps")
		11:
			# A new day: going home opens the missions by themselves; the release of the tap that
			# brought the player here must not close them
			_check(_screen() == "menu", "back on the menu after WORLDS")
			main.set("day_override", "2099-01-01")
			main.set("first_game_done", true)
			var p: Vector2 = main.get("missions_root").get("_back").get_global_rect().get_center()
			_touch(p, true)
			main.call("_show_screen", "menu")
		12:
			var p: Vector2 = main.get("missions_root").get("_back").get_global_rect().get_center()
			var auto_up := _screen() == "missions"
			_touch(p, false)
			_check(not auto_up or _screen() == "missions", "auto-opened missions survive the release of an earlier tap")
			print("auto-open fired: ", auto_up)
		13:
			print("DONE fails=", fails)
			quit(1 if fails > 0 else 0)
			return true
	step += 1
	wait = 3
	return false
