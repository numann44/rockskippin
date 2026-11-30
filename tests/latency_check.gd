extends SceneTree
## Check for the device latency compensation (scripts/latency.gd): it must remove a constant
## device delay without making the game easier for anyone.
##
## Simulated players tap with a Gaussian spread (jitter) and an own bias; the device adds a fixed
## latency. Each case plays the same random taps with compensation on and off and prints the
## PERFECT / EARLY-LATE / miss rates over the last runs (after the offset has settled).
## Windows are the base ones: PERFECT ±40 ms, EARLY/LATE ±120 ms.
##
## Run:  godot --headless --path . -s tests/latency_check.gd

const Latency := preload("res://scripts/latency.gd")
const PERFECT := 0.040
const NEAR := 0.12
const RUNS := 40
const TAPS_PER_RUN := 25
const MEASURE_LAST := 15


func _initialize() -> void:
	print("jitter  bias  latency | comp OFF: perfect  near  miss | comp ON: perfect  near  miss | offset ms")
	for jitter in [0.012, 0.020, 0.030, 0.045]:
		for bias in [0.0, -0.030, 0.020]:
			for lat in [0.0, 0.040, 0.070, 0.100, 0.140]:
				var off := _play(jitter, bias, lat, false, 7)
				var on := _play(jitter, bias, lat, true, 7)
				print("%4.0f ms %+4.0f ms %4.0f ms | %15.1f%% %4.1f%% %4.1f%% | %14.1f%% %4.1f%% %4.1f%% | %5.1f" % [
					jitter * 1000.0, bias * 1000.0, lat * 1000.0,
					off[0], off[1], off[2], on[0], on[1], on[2], on[3] * 1000.0])
	quit()


## Returns [perfect %, near %, miss %, final offset]
func _play(jitter: float, bias: float, lat: float, comp: bool, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var l = Latency.new()
	var counts := [0, 0, 0]
	for run in RUNS:
		for i in TAPS_PER_RUN:
			var raw := rng.randfn(bias, jitter) + lat
			var err: float = raw - (l.offset if comp else 0.0)
			if comp:
				l.add_tap(raw)
			if run >= RUNS - MEASURE_LAST:
				if absf(err) <= PERFECT:
					counts[0] += 1
				elif absf(err) <= NEAR:
					counts[1] += 1
				else:
					counts[2] += 1
		if comp:
			l.end_run()
	var n := float(MEASURE_LAST * TAPS_PER_RUN)
	return [counts[0] * 100.0 / n, counts[1] * 100.0 / n, counts[2] * 100.0 / n, l.offset]
