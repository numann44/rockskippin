extends SceneTree
## Times the menu screens the way a player uses them: WORLDS swipes, album page flips, missions,
## mastery. Prints the slowest frames of each step. Needs a window:
##   godot --path . --script res://tests/perf_screens.gd

var main: Node
var step := 0
var wait := 0
var last_us := 0
var label := ""
var worst := {}
var steps: Array = []


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	steps = [
		["menu", func() -> void: pass, 40],
		["open WORLDS", func() -> void: main._open_maps(0), 40],
	]
	for i in 7:
		steps.append(["WORLDS swipe %d" % (i + 1), func() -> void: main._map_go(main.theme_index + 1), 30])
	steps.append(["close WORLDS", func() -> void: main._close_maps(), 40])
	steps.append(["open album", func() -> void:
		main._open_album()
		main._show_screen("album"), 30])
	for i in 7:
		steps.append(["album page %d" % (i + 2), func() -> void: main.album_root._go(1), 30])
	steps.append(["album back to 1", func() -> void:
		for k in 7:
			main.album_root._go(-1), 30])
	steps.append(["open missions", func() -> void: main._open_missions(), 30])
	steps.append(["open mastery", func() -> void: main._open_mastery(), 30])
	steps.append(["end", func() -> void: pass, 5])


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if last_us > 0 and label != "":
		var ms := (now - last_us) / 1000.0
		worst[label] = maxf(float(worst.get(label, 0.0)), ms)
	last_us = now
	if wait > 0:
		wait -= 1
		return false
	if step >= steps.size():
		for k in worst.keys():
			print("SCREEN %-18s worst_frame_ms=%.1f" % [k, worst[k]])
		quit()
		return true
	var s: Array = steps[step]
	step += 1
	label = s[0]
	print("STEP ", label)
	var t0 := Time.get_ticks_usec()
	s[1].call()
	var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
	worst[label] = maxf(float(worst.get(label, 0.0)), call_ms)
	worst[label + " (call)"] = call_ms
	wait = s[2]
	return false
