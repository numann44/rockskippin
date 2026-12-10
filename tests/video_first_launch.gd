extends SceneTree
## Records the whole new-player experience as a movie, from a fresh (throwaway) save: TAP TO START,
## the first run, its result, the menu guide after runs 1-3, the first-open guides of WORLDS, MISSIONS,
## ALBUM and MASTERY, and a later launch that opens on the menu. Taps are real input events and show
## as a white ring. Needs a window. Run:
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --resolution 1080x2340 --fixed-fps 30 \
##     --write-movie /tmp/first_launch.avi --script res://tests/video_first_launch.gd

var main: Node
var ring_layer: CanvasLayer
var rings: Array = []
## The scripted flow: each entry is [kind, arg]
var plan: Array = []
var at := 0
var wait_left := 0.0
var skips_wanted := 0
var tapped_skip := -1
var guide_was_on := false
var guide_wait := 0.0


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save.cfg"))
	ring_layer = CanvasLayer.new()
	ring_layer.layer = 100
	root.add_child(ring_layer)
	_launch()
	plan = [
		["wait", 2.0], ["tap_at", Vector2(540, 1700)],
		["run", 9],
		["until_result", 0], ["wait", 1.2], ["tap_at", Vector2(540, 1300)], ["wait", 1.4], ["tap_at", Vector2(540, 1300)],
		# Menu guide, stage 1
		["guide", 0],
		["wait", 1.2], ["tap", "btn_play"], ["wait", 1.0], ["tap_at", Vector2(540, 1500)],
		["run", 10],
		["until_result", 0], ["wait", 1.0], ["tap_at", Vector2(540, 1300)], ["wait", 1.2], ["tap", "btn_home"],
		# Stage 2, then the screens it points at
		["guide", 0],
		["wait", 1.0], ["tap", "btn_missions"], ["guide", 0], ["wait", 0.8], ["tap_screen", ["missions_root", "_back"]],
		["wait", 1.0], ["tap", "btn_maps"], ["guide", 0], ["wait", 0.8], ["tap", "map_back"],
		["wait", 1.2], ["tap", "btn_play"], ["wait", 1.0], ["tap_at", Vector2(540, 1500)],
		["run", 6],
		["until_result", 0], ["wait", 1.0], ["tap_at", Vector2(540, 1300)], ["wait", 1.2], ["tap", "btn_home"],
		# Stage 3, the album and mastery
		["guide", 0],
		["wait", 1.0], ["tap", "btn_album"], ["guide", 0], ["wait", 0.8], ["tap_screen", ["album_root", "_back"]],
		["wait", 1.0], ["tap", "stone_card"], ["guide", 0], ["wait", 0.8], ["tap_screen", ["mastery_root", "_back"]],
		["wait", 1.5],
		# A later launch: straight to the menu
		["relaunch", 0], ["wait", 3.0], ["quit", 0],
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


func _process(delta: float) -> bool:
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
		"wait":
			if wait_left <= 0.0:
				wait_left = float(arg)
			wait_left -= real
			if wait_left > 0.0:
				return false
			wait_left = 0.0
		"tap_at":
			_touch(arg)
		"tap":
			_touch(_center(main.get(String(arg))))
		"tap_screen":
			_touch(_center((main.get(String(arg[0])) as Node).get(String(arg[1]))))
		"run":
			# Taps every landing right on time for `arg` skips, then lets the stone sink
			var st := int(main.get("state"))
			if st == 3:
				pass
			elif st != 1 or int(main.get("skips")) >= int(arg):
				if st == 1:
					return false
			else:
				var sk := int(main.get("skips"))
				# Taps on the frame closest to touchdown, as the game's own autoplay does (a movie frame is
				# not real time, so a queued input event would land late)
				if sk != tapped_skip and float(main.call("_time_to_touchdown")) <= real * 0.5 * Engine.time_scale and int(main.get("pending")) == 0:
					tapped_skip = sk
					main.call("_on_tap", false)
					_ring(Vector2(540, 1500))
				return false
		"until_result":
			if int(main.get("state")) != 3:
				return false
		"guide":
			# Waits for a guide stage, taps through it at reading pace (on its spotlight), then goes on
			var g: Control = main.get("guide")
			if not g.active:
				if guide_was_on:
					guide_was_on = false
				else:
					guide_wait += real
					if guide_wait < 4.0:
						return false
				guide_wait = 0.0
			else:
				guide_was_on = true
				guide_wait += real
				if guide_wait < 2.4:
					return false
				guide_wait = 0.0
				var b: Rect2 = g.get("box")
				_touch(g.global_position + b.get_center())
				return false
		"relaunch":
			main.call("_save")
			_launch()
		"quit":
			return true
	at += 1
	return false
