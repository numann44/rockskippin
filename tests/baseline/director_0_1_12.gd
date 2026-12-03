extends RefCounted
## Baseline: the event director as it shipped in 0.1.12, kept only so tests/teach_sim.gd can compare against it.
## Event director: the one place that decides when rhythm events happen (wind gusts, LONG and QUICK
## rhythm breaks, a small LONG-normal-QUICK pattern and RUSH). Shared by the game (main.gd) and the
## simulation (tests/adaptive_sim.gd) so both follow the same rules.
##
## The run is a chain of waves: calm, build-up, peak, rest. A wave is WAVE_SLOW skips while the rhythm
## is slow, WAVE_MID in the middle and WAVE_FAST at top tempo. Every wave adds to a budget that grows
## with the distance; each event has a cost (COST) and the director spends the budget in the build-up
## and the peak. Hard rules on top:
## - at least GAP calm skips after every event (GAP_PRESSED near the record),
## - never the same event type twice in a row,
## - RUSH only from RUSH_FROM, at least RUSH_GAP skips apart (RUSH_GAP_LATE from RUSH_LATE_LEVEL),
## - never longer than DEAD_MAX skips without an event (a LONG or QUICK is forced), and the first
##   event of a run is always a LONG or QUICK, on the 7th or 8th skip,
## - a brand-new player's first NEW_RUNS runs get NEW_BUDGET of the budget, nothing before NEW_QUIET
##   and no forced events.
## In the rest part of a wave (nothing running) the rhythm breathes: REST_SLOW slower. The first wave
## after a level up starts with SPEED UP (only while the rhythm can still get faster).
## Hidden adaptive lever "pressure" (0..1, from adaptive.gd): budget x(1 + PRESSURE_BUDGET * pressure),
## the gap after events shrinks, and patterns and RUSH are picked more often. It only ever adds.

const COST := {"long": 1.0, "quick": 1.0, "gust": 1.0, "pattern": 2.0, "rush": 3.0}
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
const SLOW_ABOVE := 0.45
const MID_ABOVE := 0.36
## Calm skips at the start of a wave (the very first wave of a run is longer: FIRST_CALM)
const CALM := 2
const FIRST_CALM := 4
## Skips at the end of a wave that are rest (slower rhythm, no new events)
const REST := 2
const REST_SLOW := 1.05
## Chance to start an affordable event on a free skip in the build-up / in the peak
const START_BUILD := 0.55
const START_PEAK := 0.9
## Budget per wave: BUDGET_BASE + BUDGET_STEP * skips, at most BUDGET_MAX; at most CARRY_MAX left over carries on
const BUDGET_BASE := 1.3
const BUDGET_STEP := 0.018
const BUDGET_MAX := 3.6
const CARRY_MAX := 1.5
## Calm skips after every event (GAP_PRESSED once the pressure passes PRESSED_AT)
const GAP := 2
const GAP_PRESSED := 1
const PRESSED_AT := 0.5
## Longest stretch without any event before a LONG or QUICK is forced (from skip DEAD_FROM)
const DEAD_MAX := 8
const DEAD_FROM := 6
const PATTERN_LEVEL := 3
const RUSH_FROM := 30
const RUSH_GAP := 22
const RUSH_GAP_LATE := 16
const RUSH_LATE_LEVEL := 10
## RUSH gap cut at full pressure
const RUSH_GAP_CUT := 0.15
const NEW_RUNS := 3
const NEW_BUDGET := 0.5
const NEW_QUIET := 8
const PRESSURE_BUDGET := 0.5

var rng := RandomNumberGenerator.new()
## Test helper: events as often as the gap rules allow (budget and chances ignored)
var test := false
## A brand-new player's first runs (set by the game before each run)
var newbie := false
## Test helper (preview captures): no events at all
var off := false

var wave_pos := 0
var wave_len := WAVE_SLOW
var first_wave := true
var budget := 0.0
## Skips landed so far, and the last skip that had an event running
var skips := 0
var last_busy := 0
var last_type := ""
var last_rush := -1000
var events := 0
## True on the landing that started a new wave
var wave_started := false
## Highest level announced with SPEED UP
var shown_level := 1


func reset() -> void:
	wave_pos = 0
	wave_len = WAVE_SLOW
	first_wave = true
	budget = 0.0
	skips = 0
	last_busy = 0
	last_type = ""
	last_rush = -1000
	events = 0
	wave_started = false
	shown_level = 1


static func wave_length(base: float) -> int:
	if base > SLOW_ABOVE:
		return WAVE_SLOW
	return WAVE_MID if base > MID_ABOVE else WAVE_FAST


func wave_budget(n: int, pressure: float) -> float:
	if newbie and n < NEW_QUIET:
		return 0.0
	var b := minf(BUDGET_MAX, BUDGET_BASE + BUDGET_STEP * n)
	if newbie:
		b *= NEW_BUDGET
	return b * (1.0 + PRESSURE_BUDGET * clampf(pressure, 0.0, 1.0))


func _calm_len() -> int:
	return FIRST_CALM if first_wave else CALM


## True in the rest part of the wave (the hop after this landing may breathe a little slower)
func resting() -> bool:
	return wave_pos > wave_len - REST


## Call once per landed skip, before picking. n = skips landed, base = the base skip time of the
## next hop, busy = an event is running or announced (gust, break, pattern, RUSH or its breather).
func advance(n: int, base: float, busy: bool, pressure: float) -> void:
	skips = n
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
		budget = minf(budget, CARRY_MAX) + wave_budget(n, pressure)


## True when this wave start should say SPEED UP (a new level the rhythm can still feel)
func speed_up(level: int, base: float, floor_hop: float, busy: bool) -> bool:
	if not wave_started or level <= shown_level or busy or base <= floor_hop + 0.004:
		return false
	shown_level = level
	return true


## Picks the event that starts on this landing: "", "long", "quick", "gust", "pattern" or "rush".
## calm = the stone is not heavy and no flight breather is on; busy as in advance();
## quick_share = share of breaks that may be QUICK at this tempo; level = speed level;
## w = the adaptive per-type weights (break_long, break_quick), pressure 0..1.
func pick(calm: bool, busy: bool, quick_share: float, level: int, w: Dictionary, pressure: float) -> String:
	if busy or not calm or off:
		return ""
	var gap := GAP_PRESSED if pressure >= PRESSED_AT else GAP
	if skips - last_busy <= gap and last_busy > 0:
		return ""
	var dead := not newbie and skips >= DEAD_FROM - 1 and skips - last_busy >= DEAD_MAX
	# The first LONG or QUICK of a run is announced by skip FIRST_CALM + 2 at the latest
	if events == 0 and not newbie and wave_pos >= FIRST_CALM + 2:
		dead = true
	var in_build := wave_pos > _calm_len() and wave_pos <= wave_len - REST
	var in_peak := in_build and wave_pos > wave_len - REST - 2
	if not (in_build or dead or test):
		return ""
	var opts := {}
	if budget >= 1.0 or dead or test:
		var wl := float(w.get("break_long", 1.0))
		var wq := float(w.get("break_quick", 1.0))
		opts["long"] = BREAK_WEIGHT * (1.0 - quick_share) * wl
		opts["quick"] = BREAK_WEIGHT * quick_share * wq
		# Wind fills in for QUICK once the tempo is too fast for it, so the mix stays varied
		opts["gust"] = GUST_WEIGHT * (1.0 + 2.0 * (0.5 - quick_share))
	if (budget >= 2.0 or test) and level >= PATTERN_LEVEL:
		opts["pattern"] = PATTERN_WEIGHT + PATTERN_PRESSED * pressure
	var rgap := RUSH_GAP_LATE if level >= RUSH_LATE_LEVEL else RUSH_GAP
	rgap = roundi(rgap * (1.0 - RUSH_GAP_CUT * clampf(pressure, 0.0, 1.0)))
	if (budget >= 3.0 or test) and skips + 1 >= RUSH_FROM and skips - last_rush >= rgap:
		opts["rush"] = RUSH_WEIGHT + RUSH_PRESSED * pressure
	opts.erase(last_type)
	if last_type == "pattern":
		# A pattern ends on its QUICK
		opts.erase("quick")
	if events == 0 and not newbie:
		for k in ["gust", "pattern", "rush"]:
			opts.erase(k)
	elif dead:
		opts.erase("pattern")
		opts.erase("rush")
		if quick_share >= 0.1:
			opts.erase("gust")
	var total := 0.0
	for k in opts:
		total += float(opts[k])
	if total <= 0.0:
		if not dead:
			return ""
		opts = {"gust": 1.0} if last_type == "long" else {"long": 1.0}
		total = 1.0
	var chance := START_PEAK if in_peak else START_BUILD
	if not dead and not test and rng.randf() >= chance:
		return ""
	var x := rng.randf() * total
	var pick := ""
	for k in opts:
		x -= float(opts[k])
		pick = k
		if x <= 0.0:
			break
	budget = maxf(0.0, budget - float(COST[pick]))
	last_type = pick
	last_busy = skips
	events += 1
	if pick == "rush":
		last_rush = skips
	return pick
