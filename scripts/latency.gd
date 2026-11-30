extends RefCounted
## Hidden, automatic input latency compensation (per device, saved locally).
##
## A phone adds a fixed delay between the moment the player sees the stone touch the water
## and the moment the game reads the tap (display pipeline + touch input). That delay makes
## every tap look late by the same amount. This learns that constant shift and subtracts it
## from each tap before it is judged.
##
## It only shifts, never widens: the PERFECT and EARLY/LATE windows keep their exact width,
## so the player's consistency (spread) still decides every grade. It only corrects lateness
## (device latency can never make a tap look early) and is clamped to MAX_OFFSET.
## It never changes during a run: the offset moves a small step between runs.

## Taps further than this from the (compensated) touchdown are not real attempts: ignored
const SAMPLE_RANGE := 0.15
## Taps kept for the estimate (the most recent ones)
const KEEP := 60
## No compensation until this many real attempts are known
const MIN_SAMPLES := 30
## Highest compensation, seconds
const MAX_OFFSET := 0.1
## Per run, the offset moves this share of the way toward the median...
const STEP_SHARE := 0.35
## ...but never more than this, seconds
const MAX_STEP := 0.012

const SECTION := "device"

## Current compensation, seconds (>= 0). Subtract it from a raw tap error.
var offset := 0.0
## Recent raw (uncompensated) tap errors of real attempts, seconds
var samples: Array = []


func load_from(cf: ConfigFile) -> void:
	offset = clampf(float(cf.get_value(SECTION, "latency_offset", 0.0)), 0.0, MAX_OFFSET)
	samples = []
	var saved = cf.get_value(SECTION, "latency_samples", [])
	if saved is Array:
		for v in saved:
			samples.append(float(v))
	while samples.size() > KEEP:
		samples.pop_front()


func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "latency_offset", offset)
	cf.set_value(SECTION, "latency_samples", samples.duplicate())


## A tap's raw error (seconds, > 0 late) to the error the game judges
func compensate(raw_err: float) -> float:
	return raw_err - offset


## Note a tap. raw_err is the uncompensated error; only real attempts are kept.
func add_tap(raw_err: float) -> void:
	if absf(raw_err - offset) >= SAMPLE_RANGE:
		return
	samples.append(raw_err)
	while samples.size() > KEEP:
		samples.pop_front()


## Median of the kept taps, or 0 with too few
func estimate() -> float:
	if samples.size() < MIN_SAMPLES:
		return 0.0
	var s := samples.duplicate()
	s.sort()
	var n := s.size()
	var m := float(s[n / 2]) if n % 2 == 1 else (float(s[n / 2 - 1]) + float(s[n / 2])) * 0.5
	return clampf(m, 0.0, MAX_OFFSET)


## Between runs: move the offset a small step toward the current estimate
func end_run() -> void:
	if samples.size() < MIN_SAMPLES:
		return
	var step := clampf((estimate() - offset) * STEP_SHARE, -MAX_STEP, MAX_STEP)
	offset = clampf(offset + step, 0.0, MAX_OFFSET)
