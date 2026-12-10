extends SceneTree
## Measures how readable a throwable's touchdown is: plays the seeded autoplay run of
## tests/feel_timing_check.gd and, for every normal skip (not a FLY), compares the DRAWN height
## (what the player sees) with the classic stone's plain arc of the same hop. Prints per throwable:
##   steep: drawn sink speed over the last 12% of the hop, relative to the classic arc (1.0 = same)
##   late:  how much of the hop is left when the drawn stone passes half its peak height (classic 0.29)
##   peak:  drawn peak height relative to the real hop height
## Run:
##   godot --headless --fixed-fps 60 --path . --script res://tests/arc_trace_check.gd -- --autoplay --rhythm-test --throwable=N

const FRAMES := 1500
var main: Node
var frames := 0
var hops: Array = []   # each: Array of [u, drawn height, real height]
var cur: Array = []
var last_skips := -1


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(4242)
	main.adaptive_rng.seed = 99
	main.rush.rng.seed = 7
	main.director.rng.seed = 7
	main.fx_rng.seed = 5


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	seed(sk * 7919 + 17)
	if sk != last_skips:
		last_skips = sk
		if cur.size() > 8:
			hops.append(cur)
		cur = []
	var st = main.stone
	if main.state == main.State.FLYING and st.airborne and not st.flying_long and st.hop_h > 0.0:
		var u: float = st.hop_u
		cur.append([u, -st.drawn_position().y, 4.0 * st.hop_h * u * (1.0 - u), st.hop_h])
	if frames >= FRAMES or (sk > 3 and main.state != main.State.FLYING):
		_report()
		return true
	return false


func _report() -> void:
	var steep := 0.0
	var late := 0.0
	var peak := 0.0
	var n := 0
	for h in hops:
		var a: Array = h
		var top := 0.0
		for p in a:
			top = maxf(top, float(p[1]))
		var hh := float(a[0][3])
		# Sink speed over the last 12% of the hop (drawn vs the plain arc)
		var d_drawn := 0.0
		var d_real := 0.0
		var i0 := -1
		for i in a.size():
			if float(a[i][0]) >= 0.88:
				i0 = i
				break
		if i0 < 0 or i0 >= a.size() - 1:
			continue
		var e: Array = a[a.size() - 1]
		var s: Array = a[i0]
		d_drawn = float(s[1]) - float(e[1])
		d_real = float(s[2]) - float(e[2])
		if d_real <= 0.0:
			continue
		# Hop left when the drawn height last passes half its peak
		var u_half := 1.0
		for i in range(a.size() - 1, -1, -1):
			if float(a[i][1]) >= top * 0.5:
				u_half = float(a[i][0])
				break
		steep += d_drawn / d_real
		late += 1.0 - u_half
		peak += top / hh
		n += 1
	print("hops=%d steep=%.2f late=%.2f peak=%.2f" % [n, steep / maxf(1, n), late / maxf(1, n), peak / maxf(1, n)])
