extends SceneTree
## Proves that a multiplier step (x2 at 3 PERFECTs in a row, x3 at 6, x4 at 10, x5 at 15) does not
## change the real-time rhythm of the run. Plays a seeded all-PERFECT autoplay run with --fixed-fps
## 60 (one frame = 1/60 real second) and measures, for every hop, the real time between two
## touchdowns against the hop's own game time. Every PERFECT hop has the same small fixed extra
## (the 0.05 s PERFECT hit stop); a hop right after a multiplier step must have exactly that same
## extra, so a player tapping to a steady beat is never thrown off. Exits with code 1 on failure.
## Rhythm events (LONG/QUICK, wind) may come; they change the hop's game time, not the extra.
## Run:
##   godot --headless --fixed-fps 60 --path . --script res://tests/combo_rhythm_check.gd -- --autoplay

const MAX_FRAMES := 4000
const SKIPS := 20
var main: Node
var frames := 0
var last_skips := -1
var last_frame := 0
var last_hop_time := 0.0
var last_mult := 1
var step_before := false
var liftoff_before := false
var last_flights := 0
var rows: Array = []


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.adaptive_rng.seed = 99
	main.rush.rng.seed = 7
	main.director.rng.seed = 7
	main.fx_rng.seed = 5


func _mult() -> int:
	var m := 1
	for s in main.MULT_STEPS:
		if int(main.combo) >= int(s):
			m += 1
	return m


func _process(_delta: float) -> bool:
	frames += 1
	seed(int(main.skips) * 7919 + 17)
	main.autoplay_early = false
	main.autoplay_late = false
	var sk: int = main.skips
	if sk != last_skips:
		if last_skips >= 1:
			var real := float(frames - last_frame) / 60.0
			rows.append({"skip": last_skips, "real": real, "hop": last_hop_time,
					"extra": real - last_hop_time, "after_step": step_before,
					"liftoff": liftoff_before})
		var m := _mult()
		step_before = m > last_mult
		# A LIFTOFF hop (FLY) has its own slow motion on purpose; it is listed but not compared
		liftoff_before = int(main.flights) != last_flights
		last_flights = int(main.flights)
		last_mult = m
		last_skips = sk
		last_frame = frames
		last_hop_time = float(main.hop_time)
		if sk >= SKIPS:
			return _report()
	if main.state != main.State.FLYING and last_skips > 0:
		print("run ended early at skip %d" % sk)
		quit(1)
		return true
	return frames >= MAX_FRAMES


func _report() -> bool:
	var plain: Array = []
	var stepped: Array = []
	for r in rows:
		print("hop after skip %2d  game %.4f s  real %.4f s  extra %+.4f s%s" % [r["skip"], r["hop"],
				r["real"], r["extra"], "   <- right after a multiplier step" if r["after_step"]
				else ("   (LIFTOFF, not compared)" if r["liftoff"] else "")])
		if r["liftoff"] and not r["after_step"]:
			continue
		(stepped if r["after_step"] else plain).append(float(r["extra"]))
	var base := 0.0
	for e in plain:
		base += e
	base /= maxf(1.0, plain.size())
	var worst := 0.0
	for e in plain + stepped:
		worst = maxf(worst, absf(e - base))
	# One frame of rounding is the only allowed difference
	var ok := stepped.size() >= 2 and worst <= 1.0 / 60.0 + 0.0005
	print("plain hops: %d, hops after a step: %d, usual extra %+.4f s, largest difference %.4f s" % [
			plain.size(), stepped.size(), base, worst])
	print("PASS: multiplier steps keep the rhythm" if ok else "FAIL: a multiplier step changes the rhythm")
	quit(0 if ok else 1)
	return true
