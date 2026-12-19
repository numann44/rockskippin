extends Node
## Helper for tests/perf_probe.gd: one copy runs first and one last in the process pass,
## so their difference is the time all game scripts take per frame.

var first := true
var other: Node
var t0 := 0
var sum_us := 0.0
var n := 0
var worst_us := 0
## Script time of the latest frame (µs)
var last_us := 0


func _process(_delta: float) -> void:
	if first:
		t0 = Time.get_ticks_usec()
	else:
		var d: int = Time.get_ticks_usec() - other.t0
		last_us = d
		sum_us += d
		n += 1
		worst_us = maxi(worst_us, d)
