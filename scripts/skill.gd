extends RefCounted
## Hidden skill profile: what this player is good and weak at. Local, per player, never shown.
## Shared by the game (main.gd) and the simulations (tests/teach_sim.gd).
##
## Kept per run (decayed, so old runs count less than new ones):
## - PERFECT rate, early/late offset (ms, < 0 = early), longest PERFECT streak, how often FLY fills,
## - per-mechanic success (MECHS): every hop inside a mechanic scores 1 for PERFECT, NEAR_SCORE for
##   EARLY/LATE and 0 for a sink,
## - which mechanic ended the last run ("killer"),
## - which mechanics the player has seen (the onboarding order, TEACH_ORDER) and whether onboarding is done.
##
## What the event director gets from it (scripts/director.gd):
## - weight(m): a mild tilt toward what this player does worse than their own plain skips (up to
##   W_MAX more often), and a little away from what they do best (down to W_MIN). A continuous slope.
##   The director's rotation (every type once per cycle) always wins over it: the tilt only changes the
##   order inside a cycle, never whether a type shows.
## - weak(m): weak mechanics get one more calm skip after them (never back to back, gaps stay).
## - streak_from(): the PERFECT streak where in-run pressure starts, relative to this player's usual streak.
## - the killer of the last run never opens the next run.

const SECTION := "skill"
const VERSION := 1
## Onboarding order: every new player meets the mechanics one at a time, in this order
const TEACH_ORDER := ["long", "quick", "gust", "speed_up", "pattern", "rush"]
## Onboarding lasts at most this many runs (and ends earlier once everything was seen in a run)
const TEACH_RUNS := 3
## Mechanics with their own success record (gusts are split by direction)
const MECHS := ["long", "quick", "tailwind", "headwind", "pattern", "rush", "speed_up"]
const DECAY := 0.9
const NEAR_SCORE := 0.6
## Mastery prior: PRIOR worth PRIOR_N hops, nudged by the early/late habit for LONG (early tappers
## struggle) and QUICK (late tappers struggle)
const PRIOR := 0.72
const PRIOR_N := 4.0
const OFFSET_PRIOR := 0.004  # mastery per ms of early/late offset (at most 0.08)
## Mechanics are judged against this player's own plain-skip level (relative mastery = mastery /
## own level), so a novice is not "weak at everything" and an expert can still have a weak spot.
## weight = 1 + W_SLOPE * (1 - relative), clamped to W_MIN..W_MAX (weak = slightly more often)
const W_SLOPE := 1.0
const W_MIN := 0.9
const W_MAX := 1.2
const WEAK_BELOW := 0.88
const STRONG_ABOVE := 1.04
const STRONG_ABS := 0.8
## Running averages (per run)
const EMA := 0.25

var d := {}
## Current run
var run_hops := {}  # mech -> [hops, score]
var run_perfect := 0
var run_taps := 0
var run_offset := 0.0
var run_offset_n := 0
var run_flights := 0


func _init() -> void:
	d = _fresh()


static func _fresh() -> Dictionary:
	var m := {}
	for k in MECHS:
		m[k] = [0.0, 0.0]
	return {
		"version": VERSION, "runs": 0, "perfect_rate": -1.0, "offset": 0.0, "streak": -1.0,
		"fly_rate": 0.0, "mech": m, "seen": [], "teach_done": false, "killer": "",
	}


## Loads the profile. Older saves without one: a player with runs_before or more runs counts as
## already onboarded, and the old adaptive event survival rates seed the mechanic records.
func load_from(cf: ConfigFile, runs_before: int, old_rates: Dictionary) -> void:
	d = _fresh()
	if cf.has_section(SECTION):
		for k in cf.get_section_keys(SECTION):
			if d.has(k) and typeof(cf.get_value(SECTION, k)) == typeof(d[k]):
				d[k] = cf.get_value(SECTION, k)
		for k in MECHS:
			if not d["mech"].has(k):
				d["mech"][k] = [0.0, 0.0]
		return
	migrate(runs_before, old_rates)


func migrate(runs_before: int, old_rates: Dictionary) -> void:
	d["runs"] = runs_before
	if runs_before >= TEACH_RUNS:
		d["seen"] = TEACH_ORDER.duplicate()
		d["teach_done"] = true
	for k in old_rates:
		var r := float(old_rates[k])
		if r >= 0.0 and d["mech"].has(k):
			d["mech"][k] = [3.0, 3.0 * r]


func save_to(cf: ConfigFile) -> void:
	if cf.has_section(SECTION):
		cf.erase_section(SECTION)
	for k in d:
		cf.set_value(SECTION, k, d[k])


# ================================================================= onboarding

## True while this run is an onboarding run
func teaching() -> bool:
	return not bool(d["teach_done"]) and int(d["runs"]) < TEACH_RUNS


## Mechanics not seen yet, in onboarding order
func unseen() -> Array:
	var out := []
	for m in TEACH_ORDER:
		if not (m in d["seen"]):
			out.append(m)
	return out


func mark_seen(m: String) -> void:
	if m in TEACH_ORDER and not (m in d["seen"]):
		d["seen"].append(m)


# ================================================================= derived

func mastery(m: String) -> float:
	var prior := PRIOR
	var off := clampf(float(d["offset"]), -20.0, 20.0)
	if m == "long":
		prior += OFFSET_PRIOR * minf(0.0, off)  # early tappers cut LONG hops short
	elif m == "quick":
		prior -= OFFSET_PRIOR * maxf(0.0, off)  # late tappers miss QUICK hops
	var a: Array = d["mech"].get(m, [0.0, 0.0])
	return (float(a[1]) + PRIOR_N * prior) / (float(a[0]) + PRIOR_N)


## This player's own level on plain skips (the same 1 / NEAR_SCORE / 0 scale)
func level() -> float:
	var pr := float(d["perfect_rate"])
	if pr < 0.0:
		return PRIOR
	return clampf(pr + NEAR_SCORE * (1.0 - pr), 0.3, 1.0)


## Mastery relative to the player's own level (1 = as good as on plain skips)
func relative(m: String) -> float:
	# The prior sits at the player's own level, so an unknown mechanic reads as 1
	var a: Array = d["mech"].get(m, [0.0, 0.0])
	var own := level()
	var prior := own
	var off := clampf(float(d["offset"]), -20.0, 20.0)
	if m == "long":
		prior += OFFSET_PRIOR * minf(0.0, off)  # early tappers cut LONG hops short
	elif m == "quick":
		prior -= OFFSET_PRIOR * maxf(0.0, off)  # late tappers miss QUICK hops
	return ((float(a[1]) + PRIOR_N * prior) / (float(a[0]) + PRIOR_N)) / own


func weight(m: String) -> float:
	return clampf(1.0 + W_SLOPE * (1.0 - relative(m)), W_MIN, W_MAX)


func weak(m: String) -> bool:
	return relative(m) < WEAK_BELOW


func strong(m: String) -> bool:
	return relative(m) > STRONG_ABOVE and mastery(m) > STRONG_ABS


## Director weights per event type (gust = the mean of both directions)
func director_weights() -> Dictionary:
	var w := {}
	for m in ["long", "quick", "pattern", "rush"]:
		w[m] = weight(m)
	w["gust"] = 0.5 * (weight("tailwind") + weight("headwind"))
	var weak_set := {}
	var strong_set := {}
	for m in ["long", "quick", "pattern", "rush"]:
		weak_set[m] = weak(m)
		strong_set[m] = strong(m)
	weak_set["gust"] = weak("tailwind") or weak("headwind")
	strong_set["gust"] = strong("tailwind") and strong("headwind")
	return {"w": w, "weak": weak_set, "strong": strong_set}


## The PERFECT streak where in-run pressure starts to build: a bit under this player's usual best streak
func streak_from() -> int:
	var s := float(d["streak"])
	if s < 0.0:
		return 10
	return clampi(roundi(s * 0.7), 6, 30)


# ================================================================= recording

func begin_run() -> void:
	run_hops = {}
	run_perfect = 0
	run_taps = 0
	run_offset = 0.0
	run_offset_n = 0
	run_flights = 0


## One judged hop. grade 2 = PERFECT, 1 = EARLY/LATE, 0 = sink. err_ms < 0 = early.
## mechs = the mechanics this hop belonged to (may be empty).
func record(grade: int, err_ms: float, mechs: Array) -> void:
	run_taps += 1
	if grade == 2:
		run_perfect += 1
	if grade > 0:
		run_offset += clampf(err_ms, -120.0, 120.0)
		run_offset_n += 1
	var s := 1.0 if grade == 2 else (NEAR_SCORE if grade == 1 else 0.0)
	for m in mechs:
		if not run_hops.has(m):
			run_hops[m] = [0.0, 0.0]
		run_hops[m][0] += 1.0
		run_hops[m][1] += s


func flight() -> void:
	run_flights += 1


## killer = the mechanic the run ended in ("" for none)
func end_run(longest_streak: int, killer: String) -> void:
	var mech: Dictionary = d["mech"]
	for m in mech:
		var a: Array = mech[m]
		a[0] = float(a[0]) * DECAY
		a[1] = float(a[1]) * DECAY
		if run_hops.has(m):
			a[0] += float(run_hops[m][0])
			a[1] += float(run_hops[m][1])
	if run_taps >= 3:
		var pr := float(run_perfect) / float(run_taps)
		d["perfect_rate"] = pr if float(d["perfect_rate"]) < 0.0 else lerpf(float(d["perfect_rate"]), pr, EMA)
	if run_offset_n >= 3:
		d["offset"] = lerpf(float(d["offset"]), run_offset / float(run_offset_n), EMA)
	d["streak"] = float(longest_streak) if float(d["streak"]) < 0.0 else lerpf(float(d["streak"]), float(longest_streak), EMA)
	d["fly_rate"] = lerpf(float(d["fly_rate"]), float(run_flights), EMA)
	d["killer"] = killer
	d["runs"] = int(d["runs"]) + 1
	if not bool(d["teach_done"]) and (unseen().is_empty() or int(d["runs"]) >= TEACH_RUNS):
		d["teach_done"] = true


func debug_line() -> String:
	var parts := []
	for m in MECHS:
		parts.append("%s %.2f" % [m, relative(m)])
	return "[skill] runs %d perfect %.2f offset %.1f streak %.1f fly %.2f killer %s seen %s | %s" % [
		int(d["runs"]), float(d["perfect_rate"]), float(d["offset"]), float(d["streak"]),
		float(d["fly_rate"]), d["killer"], ",".join(d["seen"]), " ".join(parts)]
