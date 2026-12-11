extends RefCounted
## Event director: the one place that decides when rhythm events happen (wind gusts, LONG and QUICK
## rhythm breaks, a small LONG-normal-QUICK pattern and RUSH) and when SPEED UP shows. Shared by the
## game (main.gd) and the simulations (tests/teach_sim.gd, tests/director_sim.gd, tests/adaptive_sim.gd)
## so all follow the same rules.
##
## The run is a chain of waves: calm, build-up, peak, rest. A wave is WAVE_SLOW skips while the rhythm
## is slow, WAVE_MID in the middle and WAVE_FAST at top tempo. Every wave adds to a budget that grows
## with the distance; each event has a cost (COST) and the director spends the budget in the build-up
## and the peak. Hard rules on top:
## - at least GAP calm skips after every event (GAP_PRESSED near the record, one more after a mechanic
##   this player is weak at and while relaxing),
## - never the same event type twice in a row, and the same type at most once per wave (twice in a
##   wave whose budget is WIDE_WAVE or more),
## - RUSH only from RUSH_FROM, at least RUSH_GAP skips apart (RUSH_GAP_LATE from RUSH_LATE_LEVEL),
## - never longer than DEAD_MAX skips without an event (a LONG or QUICK is forced, in onboarding runs
##   too once LONG has been shown), and the first
##   event of a run is always a LONG or QUICK, on the 5th or 6th skip.
## In the rest part of a wave (nothing running) the rhythm breathes: REST_SLOW slower. The first wave
## after a level up starts with SPEED UP (only while the rhythm can still get faster).
##
## Variety: the type that has gone longest without showing is preferred (STALE_K, over STALE_SPAN skips).
##
## FLY gauge: while a gauge fills (from the throw, or from a long flight's landing, flight_landed()),
## the director pushes events until FLY_EVENTS have come: a free skip past the calm gap then starts one
## whatever the wave part, chance or budget, so a FLY is not charged on empty water (normal play only).
##
## Onboarding (teach = true, a new player's first runs, see scripts/skill.gd): the mechanics come one at
## a time in the order of `unseen` (LONG, QUICK, wind, SPEED UP, pattern, RUSH), each alone with
## TEACH_GAP calm skips before and after it and at least TEACH_SPACE skips between two firsts. Only
## mechanics already seen fill the gaps (TEACH_BUDGET of the budget). What a short run did not show
## comes first in the next run (from TEACH_NEXT). SPEED UP is shown after a short rest, as in normal
## play. Mechanics that need some distance (SPEED UP from TEACH_SPEED_FROM, RUSH from TEACH_RUSH_FROM)
## let the next one go first while they wait. Onboarding runs are also a little more relaxed
## (TEACH_NEAR, TEACH_SLOW, applied by the game) and fill the gaps from TEACH_BUDGET of the budget.
##
## Variety comes first: every reachable type comes once per rotation cycle (ROTATION) before any comes
## again, the type away the longest is preferred, and no type passes SHARE_CAP of a run's events.
## Skill profile (skill.gd, set per run): only a mild tilt inside the cycle (weak types a little sooner,
## with one more calm skip after them). The mechanic that ended the last run never opens the next one.
## In-run tension (0..1, from the game: a long PERFECT streak, a full FLY gauge) adds pressure;
## relax() (mistakes in a row) drops that and halves the adaptive pressure until the next wave is over.
##
## Hidden adaptive lever "pressure" (0..1, from adaptive.gd): budget x(1 + PRESSURE_BUDGET * pressure),
## the gap after events shrinks, and patterns and RUSH are picked more often. It only ever adds, and
## when it drops mid-wave (past the record) its extra budget is taken back at once.

const COST := {"long": 1.0, "quick": 1.0, "gust": 1.0, "pattern": 2.0, "rush": 2.0}
## Base pick weights (LONG and QUICK share BREAK_WEIGHT by the tempo's QUICK share)
const BREAK_WEIGHT := 2.0
const GUST_WEIGHT := 0.8
const PATTERN_WEIGHT := 0.6
const RUSH_WEIGHT := 4.0
## Extra pick weight at full pressure
const PATTERN_PRESSED := 0.8
const RUSH_PRESSED := 2.0
## Wave length by the base skip time (seconds)
const WAVE_SLOW := 10
const WAVE_MID := 9
const WAVE_FAST := 8
## (0.1.27: moved with the slower rhythm floor so waves shorten at the same point of the climb)
const SLOW_ABOVE := 0.49
const MID_ABOVE := 0.41
## Calm skips at the start of a wave (the very first wave of a run is longer: FIRST_CALM)
## (map mix v3: START_BUILD 0.8 -> 1.0, START_PEAK 0.9 -> 1.0, BUDGET_BASE 1.9 -> 2.4, BUDGET_MAX 3.04 -> 3.6,
## DEAD_MAX 6 -> 5: events a little more often on every map; GAP after an event unchanged)
## (0.1.32: a bit more going on: CALM and REST 2 -> 1, START_BUILD 0.7 -> 0.8, BUDGET_BASE 1.7 -> 1.9,
## DEAD_MAX 7 -> 6; the calm GAP after every event is unchanged)
const CALM := 1
const FIRST_CALM := 3
## Skips at the end of a wave that are rest (slower rhythm, no new events)
const REST := 1
const REST_SLOW := 1.05
## Chance to start an affordable event on a free skip in the build-up / in the peak
const START_BUILD := 1.0
const START_PEAK := 1.0
## Budget per wave: BUDGET_BASE + BUDGET_STEP * skips, at most BUDGET_MAX; at most CARRY_MAX left over carries on
const BUDGET_BASE := 2.4
const BUDGET_STEP := 0.019
## (0.1.27: cap 20% lower, 3.8 -> 3.04, reached around skip 70)
const BUDGET_MAX := 3.6
const CARRY_MAX := 1.5
## Calm skips after every event (GAP_PRESSED once the pressure passes PRESSED_AT)
const GAP := 2
const GAP_PRESSED := 1
const PRESSED_AT := 0.5
## Longest stretch without any event before a LONG or QUICK is forced (from skip DEAD_FROM)
const DEAD_MAX := 5
const DEAD_FROM := 6
## Events pushed while a FLY gauge fills (see flight_landed())
const FLY_EVENTS := 2
## ...the first as soon as the calm gap allows, the next ones after FLY_WAIT quiet skips
const FLY_WAIT := 6
const PATTERN_LEVEL := 3
const RUSH_FROM := 20
const RUSH_GAP := 18
const RUSH_GAP_LATE := 16
const RUSH_LATE_LEVEL := 10
## RUSH gap cut at full pressure
const RUSH_GAP_CUT := 0.15
const PRESSURE_BUDGET := 0.5
## Variety: weight x(1 + STALE_K) for a type unseen for STALE_SPAN skips (or not yet this run)
const STALE_K := 1.5
const STALE_SPAN := 24
## A wave with at least this budget may have the same type twice
const WIDE_WAVE := 2.5
## Onboarding
const TEACH_FIRST := 6
const TEACH_NEXT := 2
const TEACH_SPACE := 3
const TEACH_GAP := 2
const TEACH_BUDGET := 0.8
const TEACH_RUSH_FROM := 10
const TEACH_SPEED_FROM := 8  # skip
## Onboarding runs are a little more relaxed than normal play: the EARLY/LATE window is TEACH_NEAR wider
## and the rhythm TEACH_SLOW slower (applied by the game)
const TEACH_NEAR := 1.2
const TEACH_SLOW := 1.04
## Skill profile and in-run tension
## Variety guarantee: every reachable type once per cycle (ROTATION), and no type above SHARE_CAP of
## the run's events once it has come SHARE_FROM times
const ROTATION := ["long", "quick", "gust", "pattern", "rush"]
const SHARE_CAP := 0.4
const SHARE_FROM := 2
const TENSION_PRESSURE := 0.35
const TENSION_START := 0.15  # extra start chance at full tension
const RELAX_KEEP := 0.5

var rng := RandomNumberGenerator.new()
## Test helper: events as often as the gap rules allow (budget and chances ignored)
var test := false
## Test helper (preview captures): no events at all
var off := false
## Onboarding run, and the mechanics this player has not seen yet (in order). Set before reset().
var teach := false
var unseen: Array = []
## Set on the landing that showed a mechanic for the first time (the game marks it seen)
var introduced := ""
## Skill profile for this run (skill.gd director_weights()): {"w": {}, "weak": {}, "strong": {}}
var skill := {}
## The mechanic that ended the last run: never the first event of this one
var avoid_first := ""
## In-run tension 0..1 (set by the game every skip)
var tension := 0.0

## Per-map mix (scripts/map_mix.gd, set with apply() before reset()): rotation, favourite type (may
## come once more per wave), extra pick weights, share cap, pattern level, RUSH distance/spacing/cost,
## no wind at all, a first event that may be wind
var rotation: Array = ROTATION.duplicate()
var fav := ""
var w_mult := {}
var share_cap := SHARE_CAP
var pattern_level := PATTERN_LEVEL
var rush_from := RUSH_FROM
var rush_gap := RUSH_GAP
var rush_gap_late := RUSH_GAP_LATE
var rush_cost: float = COST["rush"]
var no_wind := false
var first_wind := false

var wave_pos := 0
var wave_len := WAVE_SLOW
var first_wave := true
var budget := 0.0
var wave_budget_now := 0.0
## Adaptive pressure and skip count this wave's budget was set with (a later drop trims the budget)
var wave_pressure := 0.0
var wave_n := 0
## Skips landed so far, and the last skip that had an event running
var skips := 0
var last_busy := 0
var last_type := ""
var last_rush := -1000
var events := 0
var extra_gap := 0
## Types still due in the current rotation cycle, and how often each came in this run
var bag: Array = []
var run_count := {}
var relax_until := -1
var intro_at := TEACH_FIRST
var speed_pending := false
var speed_now := false
## Skip each type last started at, and how often it came in this wave
var last_at := {}
var wave_count := {}
## True on the landing that started a new wave
var wave_started := false
## Highest level announced with SPEED UP
var shown_level := 1
## Events since the throw or the last long flight's landing
var fly_events := 0


## Takes a map's mix (scripts/map_mix.gd profile()); call before reset()
func apply(p: Dictionary) -> void:
	rotation = Array(p["rotation"]).duplicate()
	fav = String(p["fav"])
	w_mult = Dictionary(p["w"]).duplicate()
	share_cap = float(p["share_cap"])
	pattern_level = int(p["pattern_level"])
	rush_from = int(p["rush_from"])
	rush_gap = int(p["rush_gap"])
	rush_gap_late = int(p["rush_gap_late"])
	rush_cost = float(p["rush_cost"])
	no_wind = bool(p["no_wind"])
	first_wind = bool(p["first_wind"])


func _wm(kind: String) -> float:
	return float(w_mult.get(kind, 1.0))


func reset() -> void:
	wave_pos = 0
	wave_len = WAVE_SLOW
	first_wave = true
	budget = 0.0
	wave_budget_now = 0.0
	wave_pressure = 0.0
	wave_n = 0
	skips = 0
	last_busy = 0
	last_type = ""
	last_rush = -1000
	events = 0
	extra_gap = 0
	bag = []
	run_count = {}
	relax_until = -1
	speed_pending = false
	speed_now = false
	last_at = {}
	wave_count = {}
	wave_started = false
	shown_level = 1
	fly_events = 0
	introduced = ""
	tension = 0.0
	unseen = unseen.duplicate()
	# A first run starts with the usual calm; later onboarding runs bring what is left early
	intro_at = TEACH_FIRST if "long" in unseen else TEACH_NEXT


static func wave_length(base: float) -> int:
	if base > SLOW_ABOVE:
		return WAVE_SLOW
	return WAVE_MID if base > MID_ABOVE else WAVE_FAST


func relaxing() -> bool:
	return skips <= relax_until


## Adaptive pressure plus in-run tension; halved (and no tension) while relaxing
func eff_pressure(pressure: float) -> float:
	var p := clampf(pressure, 0.0, 1.0)
	if relaxing():
		return p * RELAX_KEEP
	return clampf(p + TENSION_PRESSURE * clampf(tension, 0.0, 1.0), 0.0, 1.0)


func wave_budget(n: int, pressure: float) -> float:
	return _base_budget(n) * (1.0 + PRESSURE_BUDGET * eff_pressure(pressure))


func _base_budget(n: int) -> float:
	var b := minf(BUDGET_MAX, BUDGET_BASE + BUDGET_STEP * n)
	if teach:
		b *= TEACH_BUDGET
	return b


func _calm_len() -> int:
	return FIRST_CALM if first_wave else CALM


## True in the rest part of the wave (the hop after this landing may breathe a little slower)
func resting() -> bool:
	return wave_pos > wave_len - REST


## Mistakes in a row: no tension, half the adaptive pressure and one more calm skip, until the next wave is over
func relax() -> void:
	relax_until = skips + (wave_len - wave_pos) + wave_len


## Call once per landed skip, before picking. n = skips landed, base = the base skip time of the
## next hop, busy = an event is running or announced (gust, break, pattern, RUSH or its breather).
func advance(n: int, base: float, busy: bool, pressure: float) -> void:
	skips = n
	introduced = ""
	if busy:
		last_busy = n
	wave_started = false
	wave_pos += 1
	if wave_pos > wave_len:
		wave_pos = 1
		first_wave = false
	if wave_pos == 1:
		wave_len = wave_length(base)
		wave_started = true
		wave_budget_now = wave_budget(n, pressure)
		budget = minf(budget, CARRY_MAX) + wave_budget_now
		wave_pressure = clampf(pressure, 0.0, 1.0)
		wave_n = n
		wave_count = {}
		if speed_pending:
			# Onboarding: the rest is over, this wave starts with the first SPEED UP
			speed_pending = false
			speed_now = true
			unseen.erase("speed_up")
			introduced = "speed_up"
			intro_at = n + TEACH_SPACE
			last_busy = n
	elif pressure < wave_pressure:
		# The adaptive pressure dropped mid-wave (past the record): take its extra budget back now,
		# so the extra events end within a skip or two instead of at the end of the wave
		var cut := _base_budget(wave_n) * PRESSURE_BUDGET * (wave_pressure - maxf(0.0, pressure))
		if relaxing():
			cut *= RELAX_KEEP
		budget = maxf(0.0, budget - cut)
		wave_budget_now = maxf(0.0, wave_budget_now - cut)
		wave_pressure = maxf(0.0, pressure)


## A long flight landed: a new FLY gauge starts filling (its first events are pushed, see FLY_EVENTS)
func flight_landed() -> void:
	fly_events = 0


## True when this wave start should say SPEED UP (a new level the rhythm can still feel)
func speed_up(level: int, base: float, floor_hop: float, busy: bool) -> bool:
	if speed_now:
		speed_now = false
		shown_level = level
		return true
	if not wave_started or level <= shown_level or busy or base <= floor_hop + 0.004:
		return false
	if teach and "speed_up" in unseen:
		# Onboarding: SPEED UP waits for its turn (the director sets up a short rest before it)
		return false
	shown_level = level
	return true


func _w(kind: String) -> float:
	return float(skill.get("w", {}).get(kind, 1.0))


func _weak(kind: String) -> bool:
	return bool(skill.get("weak", {}).get(kind, false))


## Onboarding: may this mechanic be shown for the first time on this landing?
func _ready_to_teach(m: String, level: int) -> bool:
	match m:
		"speed_up":
			return skips >= TEACH_SPEED_FROM
		"rush":
			return skips + 1 >= TEACH_RUSH_FROM
		"pattern":
			return not ("long" in unseen or "quick" in unseen)
	return true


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
			"gust":
				if no_wind:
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


func _commit(pick: String) -> String:
	budget = maxf(0.0, budget - (rush_cost if pick == "rush" else float(COST[pick])))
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


## Onboarding pick: the next mechanic to show for the first time ("" if none is due).
func _teach_pick(level: int) -> String:
	if skips < intro_at:
		return ""
	var gap_ok := skips - last_busy > TEACH_GAP or last_busy == 0
	for m in unseen:
		if not _ready_to_teach(m, level):
			continue
		if m != "speed_up" and not gap_ok:
			return ""
		if m == "speed_up":
			# (the rest before it is calm itself, so it does not wait for the gap)
			# A short rest, then the wave restarts with SPEED UP
			if not speed_pending:
				speed_pending = true
				if wave_pos < wave_len - REST:
					wave_pos = wave_len - REST
			return ""
		unseen.erase(m)
		introduced = m
		intro_at = skips + TEACH_SPACE
		return _commit(m)
	return ""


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
		opts["long"] = BREAK_WEIGHT * (1.0 - quick_share) * wl * _w("long") * _wm("long")
		opts["quick"] = BREAK_WEIGHT * quick_share * wq * _w("quick") * _wm("quick")
		# Wind fills in for QUICK once the tempo is too fast for it, so the mix stays varied
		opts["gust"] = GUST_WEIGHT * (1.0 + 2.0 * (0.5 - quick_share)) * _w("gust") * _wm("gust")
	if (budget >= 2.0 or test) and (level >= pattern_level or teach):
		opts["pattern"] = (PATTERN_WEIGHT + PATTERN_PRESSED * p) * _w("pattern") * _wm("pattern")
	var rgap := rush_gap_late if level >= RUSH_LATE_LEVEL else rush_gap
	rgap = roundi(rgap * (1.0 - RUSH_GAP_CUT * p))
	if (budget >= rush_cost or test) and skips + 1 >= rush_from and skips - last_rush >= rgap:
		opts["rush"] = (RUSH_WEIGHT + RUSH_PRESSED * p) * _w("rush") * _wm("rush")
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
		if int(wave_count.get(k, 0)) >= cap + (1 if k == fav and not teach else 0):
			opts.erase(k)
	if no_wind:
		opts.erase("gust")
	if events == 0 and not teach:
		for k in ["gust", "pattern", "rush"]:
			if k == "gust" and first_wind:
				continue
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
		if no_wind:
			opts = {"quick": 1.0} if last_type == "long" else {"long": 1.0}
		else:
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
