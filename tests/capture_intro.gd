extends SceneTree
## Records the animated opening (scripts/intro.gd) handing over to the menu, and checks that its
## first frame is the boot still drawn the way the engine draws it (Cover).
## Needs a window. Set the window size with an override.cfg next to project.godot
## (display/window/size/window_width_override / window_height_override), then:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 \
##     --fixed-fps 30 --write-movie /tmp/v/intro.avi --script res://tests/capture_intro.gd -- --out=/tmp/v
## Options: --still=0.6 shows the boot still alone first (as the phone does), --tap=0.9 skips at
## that second, --shots=0,0.5,1.0 saves stills at those seconds, --first-launch opens on TAP TO START.

var out_dir := "user://shots"
var main: Node
var still := 0.0
var tap_at := -1.0
var shots: Array = []
var first_launch := false
var cover: TextureRect
var t := 0.0
var started := false
var ended_at := -1.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--still="):
			still = float(a.get_slice("=", 1))
		elif a.begins_with("--tap="):
			tap_at = float(a.get_slice("=", 1))
		elif a.begins_with("--shots="):
			for s in a.get_slice("=", 1).split(","):
				shots.append(float(s))
		elif a == "--first-launch":
			first_launch = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	if still > 0.0:
		# The engine's boot image, drawn the same way (Cover on the boot colour)
		cover = TextureRect.new()
		cover.texture = load("res://art/ui/boot_splash.png")
		cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		var cl := CanvasLayer.new()
		cl.layer = 127
		cl.add_child(cover)
		root.add_child(cl)
	else:
		_start()


func _start() -> void:
	started = true
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "title" if first_launch else "menu")
	root.add_child(main)
	current_scene = main
	if cover != null:
		cover.get_parent().queue_free()


func _snap(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func _process(delta: float) -> bool:
	t += delta
	if not started:
		if t >= still:
			_start()
		return false
	var since := t - still
	for s in shots.duplicate():
		if since >= s - 0.001:
			shots.erase(s)
			_snap("intro_%04d" % int(round(s * 1000.0)))
	if tap_at >= 0.0 and since >= tap_at:
		tap_at = -1.0
		for c in main.get_children():
			if c.has_method("skip"):
				c.skip()
	var intro_alive := false
	for c in main.get_children():
		if c.has_method("skip"):
			intro_alive = true
	if not intro_alive and ended_at < 0.0:
		ended_at = t
	# Keep a second of the menu after the hand-over
	return ended_at >= 0.0 and t - ended_at > 1.0 and shots.is_empty()
