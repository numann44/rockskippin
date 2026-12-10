extends SceneTree
## Switches backgrounds and throwables many times in the menu and checks that the scene
## is never reloaded, nothing leaks and each switch costs little main-thread time.
## With a window (not --headless) it also prints the longest frame right after the switches.
## Run: godot --headless --path . --script res://tests/switch_check.gd

const Themes := preload("res://scripts/themes.gd")
const Throwables := preload("res://scripts/throwables.gd")


func _initialize() -> void:
	_run.call_deferred()


var longest_frame_ms := 0.0


## Waits n frames and remembers the longest frame-to-frame gap seen.
func _frames(n: int) -> void:
	var last := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		longest_frame_ms = maxf(longest_frame_ms, (now - last) / 1000.0)
		last = now


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main
	await _frames(90)
	var settle_ms := longest_frame_ms
	longest_frame_ms = 0.0
	# Typical frame before any switch
	await _frames(60)
	var idle_ms := longest_frame_ms
	longest_frame_ms = 0.0
	var start_nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - _transient_nodes()
	var worst := 0.0
	var total := 0.0
	var n := 0
	for round in 3:
		for i in Themes.all().size():
			# Give background loads a little time, like a player tapping
			await _frames(25)
			var t0 := Time.get_ticks_usec()
			current_scene.call("_change_theme", 1)
			var dt := (Time.get_ticks_usec() - t0) / 1000.0
			worst = maxf(worst, dt)
			total += dt
			n += 1
		for i in Throwables.all().size():
			await _frames(25)
			var t0 := Time.get_ticks_usec()
			current_scene.call("_change_throwable", 1)
			var dt := (Time.get_ticks_usec() - t0) / 1000.0
			worst = maxf(worst, dt)
			total += dt
			n += 1
	# Rapid switching: several taps inside one fade
	for i in 6:
		current_scene.call("_change_theme", -1 if i % 2 else 1)
		current_scene.call("_change_throwable", 1)
		await _frames(2)
	await _frames(60)
	var switch_ms := longest_frame_ms
	longest_frame_ms = 0.0
	# Play a little, then go back to the menu (also without a reload)
	current_scene.call("_show_screen", "play")
	current_scene.call("_throw")
	await _frames(90)
	current_scene.call("_go_home")
	await _frames(60)
	var end_nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - _transient_nodes()
	var same_scene := current_scene == main and is_instance_valid(main)
	print("longest frame: idle %.1f ms, while switching %.1f ms, play + home %.1f ms (startup %.1f ms)" % [idle_ms, switch_ms, longest_frame_ms, settle_ms])
	print("switches=%d avg_ms=%.2f worst_ms=%.2f nodes %d -> %d same_scene=%s" % [n, total / n, worst, start_nodes, end_nodes, same_scene])
	var ok := same_scene and absf(end_nodes - start_nodes) <= 2
	print("SWITCH_CHECK " + ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)


## Nodes that come and go on their own: landmark sprites (landmarks.gd, how many stand on screen
## depends on random gaps), ambient props on the scenery, the map's bubbles and floaters, and splash particles. They are left out
## of the leak count.
func _transient_nodes() -> int:
	var c := 0
	for m in current_scene.find_children("*", "Parallax2D", true, false):
		if m.has_method("setup"):
			c += m.get_child_count()
		else:
			# A scenery strip: its first child is the strip, the rest are ambient props (birds, leaves)
			c += maxi(0, m.get_child_count() - 1)
	var b = current_scene.get("biome")
	if b is Node and is_instance_valid(b):
		c += (b as Node).get_child_count()
	c += current_scene.find_children("*", "CPUParticles2D", true, false).size()
	return c
