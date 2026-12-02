extends SceneTree
## Plays an autoplay run in the real game and prints which rhythm event each hop had, as one timeline
## (same letters as tests/director_sim.gd, plus S where SPEED UP showed). Long flights are kept off so
## the run shows the director's own rhythm.
## Run: godot --headless --path . --fixed-fps 60 -s tests/director_check.gd -- --autoplay [--skips=60]

var main: Node
var frames := 0
var max_skips := 60
var last_skips := -1
var line := ""
var speed_ups := []
var hops := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skips="):
			max_skips = int(a.get_slice("=", 1))
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func _process(_delta: float) -> bool:
	frames += 1
	if main.state == main.State.FLYING:
		main.energy = 0
		if main.skips != last_skips and main.skips > 0:
			last_skips = main.skips
			var ch := "."
			if main.rhythm_break != 0:
				ch = "L" if main.rhythm_break > 0 else "Q"
			elif main.rushing:
				ch = "R"
			elif main.rush.warn:
				ch = "!"
			elif main.rush.breather > 0 or main.rush.busy():
				ch = "r"
			elif main.gust_root.visible and main.gust_dir != 0 and main.cur_event in ["tailwind", "headwind"]:
				ch = "W"
			elif main.director.resting() and not main.events_busy:
				ch = "~"
			if main.director.wave_started and main.director.shown_level == main.speed_level and main.speed_level > 1 \
					and not speed_ups.has(main.speed_level):
				speed_ups.append(main.speed_level)
				ch = "S"
			line += ch
			hops.append("%.3f" % main.hop_time)
	if main.state == main.State.RESULT or main.skips >= max_skips or frames > 60 * 600:
		print("skips %d" % main.skips)
		for i in range(0, line.length(), 40):
			print("  %3d  %s" % [i + 1, line.substr(i, 40)])
		print("SPEED UP at levels: ", speed_ups)
		print("hop times: ", ", ".join(hops.slice(0, 40)))
		quit()
		return true
	return false
