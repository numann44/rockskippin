extends SceneTree
## Checks that a throwable's feel (scripts/throwables.gd) is presentation only: plays the same
## seeded autoplay run (PERFECTs with a slip every few skips, rhythm events on) and prints every
## skip's gameplay values. The output must be identical for every throwable.
## Run (once per throwable, then diff the outputs):
##   godot --headless --fixed-fps 60 --path . --script res://tests/feel_timing_check.gd -- --autoplay --rhythm-test --throwable=N

const FRAMES := 3000
var main: Node
var frames := 0
var last_skips := -1
var started := false


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	# main randomizes in _ready: seed every random stream the gameplay uses afterwards
	seed(4242)
	main.adaptive_rng.seed = 99
	main.rush.rng.seed = 7
	main.director.rng.seed = 7
	# Obstacle picks use the presentation stream; seed it too so runs repeat exactly
	main.fx_rng.seed = 5


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	# Reseed every frame from the skip count, so random rhythm events depend only on the run
	# itself, never on how many random numbers effects (particles, shake) used before
	seed(sk * 7919 + 17)
	# Slip (tap a bit early) on some skips so heavy, drag and the meter risk paths run too
	main.autoplay_early = sk % 7 == 3 or sk % 11 == 5
	if main.state == main.State.FLYING:
		started = true
	if sk != last_skips:
		last_skips = sk
		print("skip=%d hop_time=%.6f height=%.4f to_x=%.3f speed=%.4f score=%d combo=%d near=%d win=%.5f break=%d gust=%d rush=%s pos=(%.3f,%.3f)" % [
			sk, main.hop_time, main.hop_height, main.hop_to_x, main.hop_speed, main.score, main.combo,
			main.near_streak, main.perfect_win, main.rhythm_break, main.gust_dir, str(main.rushing),
			main.stone.position.x, main.stone.position.y])
	if started and main.state != main.State.FLYING:
		print("end state=%d frames=%d score=%d skips=%d x=%.3f" % [main.state, frames, main.score, main.skips, main.stone.position.x])
		return true
	return frames >= FRAMES
