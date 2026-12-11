extends "res://scripts/director.gd"
## Test-only director for tests/map_mix_sim.gd: the real director with per-map knobs (pick weights,
## RUSH distance/spacing/cost, budget scale). Mirrors pick() and _refill_bag() of scripts/director.gd.

var w_mult := {"long": 1.0, "quick": 1.0, "gust": 1.0, "pattern": 1.0, "rush": 1.0}
var rush_from := RUSH_FROM
var rush_gap := RUSH_GAP
var rush_gap_late := RUSH_GAP_LATE
var rush_cost := 2.0
var budget_mult := 1.0
var share_cap := SHARE_CAP
var pattern_level := PATTERN_LEVEL
## Rotation cycle: a type listed twice comes twice per cycle
## The map's favourite type may come once more per wave
var fav := ""
var rotation: Array = ROTATION.duplicate()


func _base_budget(n: int) -> float:
	var b := minf(BUDGET_MAX, BUDGET_BASE + BUDGET_STEP * n) * budget_mult
	if teach:
		b *= TEACH_BUDGET
	return b


func _commit(pick: String) -> String:
	var c := rush_cost if pick == "rush" else float(COST[pick])
	budget = maxf(0.0, budget - c)
	last_type = pick
	last_busy = skips
	last_at[pick] = skips
	wave_count[pick] = int(wave_count.get(pick, 0)) + 1
	events += 1
	fly_events += 1
	extra_gap = 1 if _weak(pick) else 0
	bag.erase(pick)
	run_count[pick] = int(run_count.get(pick, 0)) + 1
	if pick == "rush":
		last_rush = skips
	return pick


## Starts a new rotation cycle once every reachable type had its turn. Types that cannot come for a
## while (QUICK once the tempo is too fast, the pattern before its level, RUSH before its distance)
## are left out so the cycle never waits on them.
func _refill_bag(quick_share: float, level: int) -> void:
	var reach := []
	for k in rotation:
		match k:
			"quick":
				if quick_share < 0.05:
					continue
			"pattern":
				if level < pattern_level and not teach:
					continue
			"rush":
				if skips + 1 < rush_from:
					continue
		if teach and k in unseen:
			continue
		reach.append(k)
	var left := bag.filter(func(k): return k in reach)
	if left.is_empty():
		bag = reach
	else:
		bag = left


## Picks the event that starts on this landing: "", "long", "quick", "gust", "pattern" or "rush".
## calm = the stone is not heavy and no flight breather is on; busy as in advance();
## quick_share = share of breaks that may be QUICK at this tempo; level = speed level;
## w = the adaptive per-type weights (break_long, break_quick), pressure 0..1.
func pick(calm: bool, busy: bool, quick_share: float, level: int, w: Dictionary, pressure: float) -> String:
	if busy or not calm or off or speed_pending:
		return ""
	var teaching := teach and not unseen.is_empty() and not test
	if teaching:
		var t := _teach_pick(level)
		if t != "" or speed_pending:
			return t
		if skips >= intro_at - 1 and unseen.any(func(m): return _ready_to_teach(m, level)):
			# Nothing else may take the spot of a first time (or the skip right before one)
			return ""
	var p := eff_pressure(pressure)
	var gap := GAP_PRESSED if pressure >= PRESSED_AT and not relaxing() else GAP
	if teach:
		gap = maxi(gap, TEACH_GAP)
	gap += extra_gap
	if skips - last_busy <= gap and last_busy > 0:
		return ""
	# (onboarding too, once LONG has been shown: the safety net never waits on a first time)
	var dead := (not teach or not ("long" in unseen)) and skips >= DEAD_FROM - 1 and skips - last_busy >= DEAD_MAX
	# The first LONG or QUICK of a run is announced by skip FIRST_CALM + 2 at the latest
	if events == 0 and not teach and wave_pos >= FIRST_CALM + 2:
		dead = true
	var in_build := wave_pos > _calm_len() and wave_pos <= wave_len - REST
	var in_peak := in_build and wave_pos > wave_len - REST - 2
	# A filling FLY gauge gets its first events whatever the wave part (normal play, after the first event)
	var push := not teach and events > 0 and (fly_events == 0 or (fly_events < FLY_EVENTS and skips - last_busy >= FLY_WAIT))
	if not (in_build or dead or test or push):
		return ""
	var opts := {}
	if budget >= 1.0 or dead or test or push:
		var wl := float(w.get("break_long", 1.0))
		var wq := float(w.get("break_quick", 1.0))
		opts["long"] = BREAK_WEIGHT * (1.0 - quick_share) * wl * _w("long") * float(w_mult["long"])
		opts["quick"] = BREAK_WEIGHT * quick_share * wq * _w("quick") * float(w_mult["quick"])
		# Wind fills in for QUICK once the tempo is too fast for it, so the mix stays varied
		opts["gust"] = GUST_WEIGHT * (1.0 + 2.0 * (0.5 - quick_share)) * _w("gust") * float(w_mult["gust"])
	if (budget >= 2.0 or test) and (level >= pattern_level or teach):
		opts["pattern"] = (PATTERN_WEIGHT + PATTERN_PRESSED * p) * _w("pattern") * float(w_mult["pattern"])
	var rgap := rush_gap_late if level >= RUSH_LATE_LEVEL else rush_gap
	rgap = roundi(rgap * (1.0 - RUSH_GAP_CUT * p))
	if (budget >= rush_cost or test) and skips + 1 >= rush_from and skips - last_rush >= rgap:
		opts["rush"] = (RUSH_WEIGHT + RUSH_PRESSED * p) * _w("rush") * float(w_mult["rush"])
	if teach:
		# Onboarding: only mechanics this player has already met
		for k in opts.keys():
			if k in unseen:
				opts.erase(k)
	opts.erase(last_type)
	if last_type == "pattern":
		# A pattern ends on its QUICK
		opts.erase("quick")
	# The same type at most once per wave (twice in a big wave)
	var cap := 2 if wave_budget_now >= WIDE_WAVE else 1
	for k in opts.keys():
		if int(wave_count.get(k, 0)) >= cap + (1 if k == fav else 0):
			opts.erase(k)
	if events == 0 and not teach:
		for k in ["gust", "pattern", "rush"]:
			opts.erase(k)
	elif dead:
		opts.erase("pattern")
		opts.erase("rush")
		if quick_share >= 0.1:
			opts.erase("gust")
	if events == 0 and avoid_first != "" and opts.size() > 1:
		# What ended the last run does not open this one
		opts.erase(avoid_first)
	# No type above SHARE_CAP of this run's events
	for k in opts.keys():
		var c := int(run_count.get(k, 0))
		if c >= SHARE_FROM and float(c + 1) > share_cap * float(events + 1) and opts.size() > 1:
			opts.erase(k)
	# Rotation: types still due in this cycle come first, whatever their weights
	_refill_bag(quick_share, level)
	var due := {}
	for k in opts:
		# RUSH keeps its own spacing (RUSH_GAP) and may come whenever it is affordable
		if k in bag or k == "rush":
			due[k] = opts[k]
	if not due.is_empty():
		opts = due
	var total := 0.0
	for k in opts:
		# Variety: the longer a type has been away, the likelier it is
		var away := float(skips - int(last_at.get(k, -STALE_SPAN)))
		opts[k] = float(opts[k]) * (1.0 + STALE_K * clampf(away / STALE_SPAN, 0.0, 1.0))
		total += float(opts[k])
	if total <= 0.0:
		if not dead:
			return ""
		opts = {"gust": 1.0} if last_type == "long" else {"long": 1.0}
		total = 1.0
	var chance := START_PEAK if in_peak else START_BUILD
	chance = minf(1.0, chance + TENSION_START * (0.0 if relaxing() else clampf(tension, 0.0, 1.0)))
	if not dead and not test and not push and rng.randf() >= chance:
		return ""
	var x := rng.randf() * total
	var pick := ""
	for k in opts:
		x -= float(opts[k])
		pick = k
		if x <= 0.0:
			break
	return _commit(pick)
