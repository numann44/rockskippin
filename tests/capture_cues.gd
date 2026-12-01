extends SceneTree
## Plays an autoplay run and saves screenshots of the in-run cues (wind, rhythm break, RUSH,
## PERFECT feedback, flight meter, buoys) and the result screen so their layout can be compared before and after a change.
## Needs a window (not --headless). Run:
##   godot --path . --script res://tests/capture_cues.gd -- --autoplay --rhythm-test --out=/tmp/shots --tag=after

var out_dir := "user://shots"
var tag := "shot"
var main: Node
var shots := {}
var pending: Array = []  # [name, frames_left]
var last_gust := 0
var last_break := 0
var last_rush := false
var frames := 0
var slip_at := -1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func _want(name: String, delay_frames: int) -> void:
	if shots.has(name):
		return
	shots[name] = true
	pending.append([name, delay_frames])


func _process(_delta: float) -> bool:
	frames += 1
	if frames < 30:
		return false
	if frames == 30:
		# Pretend there is a 35 m record so the record buoy shows (ignored by builds without it)
		(main.get("buoys") as Node).set("record_m", 35)
	var gust: int = main.get("gust_left")
	var brk: int = main.get("rhythm_break")
	var rush: bool = main.get("rushing")
	var skips: int = main.get("skips")
	if skips == 2:
		_want("perfect", 8)
	if gust > 0 and last_gust == 0:
		_want("wind_start", 14)
	if gust == 2 and last_gust == 3:
		_want("wind_mid", 20)
	if brk != 0 and last_break == 0:
		_want("rhythm_break", 14)
	# The flight meter while it charges, then right after one forced EARLY tap
	var energy: int = main.get("energy")
	if energy == 8 and slip_at < 0:
		_want("fly_meter", 10)
		slip_at = skips
		main.set("autoplay_early", true)
	if slip_at >= 0 and skips > slip_at and main.get("autoplay_early"):
		main.set("autoplay_early", false)
		_want("fly_risk", 16)
	if (main.get("stone") as Node2D).position.x > 1500.0:
		_want("buoys", 1)
	if rush and not last_rush:
		_want("rush", 12)
	# The warning hop before a RUSH (orange streaks), when the build has one
	var r = main.get("rush")
	if r is RefCounted and bool(r.get("warn")):
		_want("rush_warn", 14)
	if r is RefCounted and not rush and last_rush and int(r.get("perfect_run")) >= 3:
		_want("rush_escaped", 10)
	last_gust = gust
	last_break = brk
	last_rush = rush
	for p in pending.duplicate():
		p[1] -= 1
		if p[1] <= 0:
			var img := root.get_texture().get_image()
			img.save_jpg("%s/%s-%s.jpg" % [out_dir, tag, p[0]], 0.88)
			print("saved ", p[0], " at skip ", skips)
			pending.erase(p)
	# After the in-run moments, stop tapping so the stone sinks, then capture the result screen
	# A heavy stone: two EARLY taps in a row once the rest is captured
	if shots.has("rush_escaped") and shots.has("fly_risk") and not rush and pending.is_empty() and not shots.has("heavy"):
		main.set("autoplay_early", true)
		if int(main.get("near_streak")) >= 2:
			main.set("autoplay_early", false)
			_want("heavy", 12)
	if shots.has("heavy") and not rush and pending.is_empty() and not shots.has("result"):
		main.set("autoplay", false)
		# A low best so the result card shows the NEW BEST ribbon (test runs never save)
		main.set("best_score", 1)
		if (main.get("result_root") as Control).visible:
			_want("result", 160)
	if shots.has("result") and pending.is_empty():
		return true
	return frames > 60 * 240
