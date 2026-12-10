extends SceneTree
## Records the pause flow for review: pause button, PLAY with the 3-2-1 countdown, the app going
## to the background mid-run and coming back paused, and (part 2) a fresh start after the game
## was closed from the album (opens like any fresh start). Needs a window (not --headless). Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##       --fixed-fps 30 --script res://tests/capture_pause.gd -- --autoplay --out=/tmp/pause/1
##   xvfb-run ... --script res://tests/capture_pause.gd -- --part=2 --out=/tmp/pause/2

var out_dir := "user://pause"
var part := 1
var main: Node
var frames := 0
var shot := 0
## Black frames stand for the phone's home screen while the game is in the background
var hidden := false
var steps: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--part="):
			part = int(a.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.rush.rng.seed = 7
	main.director.rng.seed = 7
	var s := 30
	if part == 1:
		# [frame, action]
		steps = [
			[s * 4, "pause_button"],
			[s * 5 + 15, "play"],
			[s * 9, "hide"],
			[s * 10, "show"],
			[s * 11 + 15, "play"],
			[s * 15, "end"],
		]
	else:
		steps = [
			[s * 1, "album"],
			[s * 3, "hide"],
			[s * 4, "reopen"],
			[s * 6, "end"],
		]


func _save() -> void:
	var img: Image
	if hidden:
		img = Image.create(540, 1170, false, Image.FORMAT_RGB8)
		img.fill(Color(0.05, 0.05, 0.07))
	else:
		img = root.get_viewport().get_texture().get_image()
		img.resize(540, 1170, Image.INTERPOLATE_BILINEAR)
	img.save_jpg("%s/f%05d.jpg" % [out_dir, shot], 0.9)
	shot += 1


func _tap(c: Control) -> void:
	main.call("_press", c)


func _process(_delta: float) -> bool:
	frames += 1
	while not steps.is_empty() and frames >= int(steps[0][0]):
		var act := String(steps.pop_front()[1])
		match act:
			"pause_button":
				_tap(main.pause_btn)
				main.call("_set_paused", true)
			"play":
				_tap(main.btn_resume)
				main.call("_resume_run")
			"hide":
				# What Android sends when the player presses home (autoplay is only for recording)
				var ap: bool = main.autoplay
				main.autoplay = false
				main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
				main.autoplay = ap
				hidden = true
			"show":
				main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
				main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
				hidden = false
			"album":
				main.call("_show_screen", "menu")
				main.call("_open_album")
			"reopen":
				# The OS closed the game in the background: a brand new start
				main.queue_free()
				main.get_script().set("screen", "title")
				main = load("res://scenes/main.tscn").instantiate()
				root.add_child(main)
				current_scene = main
				hidden = false
			"end":
				return true
	if frames > 3:
		_save()
	return false
