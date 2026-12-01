extends RefCounted
## RUSH: a short stretch of quicker skips worth double points.
## Shared by the game (main.gd) and the simulation (tests/adaptive_sim.gd) so both follow the same rules.
##
## - The first RUSH comes no earlier than skip FIRST. After one ends, the next one comes after a random
##   gap of GAP skips, shrinking to GAP_LATE from LATE_FROM to LATE_FULL.
## - One hop before it starts the speed streaks turn orange (the warning hop, normal speed).
## - It lasts at most MAX_HOPS skips and ends at once after ESCAPE PERFECTs in a row inside it
##   (escaped: a small bonus). Then BREATHER gives two slightly slower skips.
## - Each RUSH is POWER_MIN..POWER_MAX quicker (eased in and out by RAMP); harder ones get more common
##   as the run goes on.
## - It never starts while the stone is heavy, during a wind gust, a long flight or its breather
##   (it waits until calm), and nothing else (gusts, rhythm breaks) starts during the warning, the
##   RUSH or its breather.
## - Hidden adaptive lever (0..1): the gap gets up to LEVER_GAP_CUT shorter and the RUSH up to
##   LEVER_POWER quicker.

const FIRST := 30
const GAP := Vector2i(16, 24)
const GAP_LATE := Vector2i(12, 18)
const LATE_FROM := 10
const LATE_FULL := 15
const MAX_HOPS := 6
const ESCAPE := 3
const POWER_MIN := 0.10
const POWER_MAX := 0.20
## Share of the power on each RUSH hop (eases in and out)
const RAMP := [0.6, 1.0, 1.0, 1.0, 1.0, 0.7]
const BREATHER := [1.1, 1.05]
const SCORE_MULT := 2
## Escape bonus, times the multiplier
const ESCAPE_BONUS := 8
const LEVER_GAP_CUT := 0.15
const LEVER_POWER := 0.03

## Earliest skip for the first RUSH (tests lower it)
var first := FIRST
## True while the hop in the air is a RUSH hop
var active := false
## True while the hop in the air is the warning hop before a RUSH
var warn := false
## Skips until the next RUSH may start
var gap := FIRST
## RUSH hops landed so far, and PERFECTs in a row inside this RUSH
var hops := 0
var perfect_run := 0
var power := 0.15
var breather := 0
var rng := RandomNumberGenerator.new()


func reset() -> void:
	active = false
	warn = false
	gap = first
	hops = 0
	perfect_run = 0
	breather = 0


## True while no other rhythm event may start (warning, RUSH or its breather)
func busy() -> bool:
	return active or warn or breather > 0


## Hops left in the current RUSH, counting the one in the air
func hops_left() -> int:
	return MAX_HOPS - hops


## Ends a RUSH without a breather (for example when a long flight launches)
func abort(level: int, lever: float) -> void:
	if active:
		active = false
		gap = next_gap(level, lever)
	warn = false
	breather = 0


func next_gap(level: int, lever: float) -> int:
	var t := clampf(float(level - LATE_FROM) / float(LATE_FULL - LATE_FROM), 0.0, 1.0)
	var lo := roundi(lerpf(GAP.x, GAP_LATE.x, t))
	var hi := roundi(lerpf(GAP.y, GAP_LATE.y, t))
	return maxi(8, roundi(rng.randi_range(lo, hi) * (1.0 - LEVER_GAP_CUT * clampf(lever, 0.0, 1.0))))


func pick_power(skips: int, lever: float) -> float:
	# Early on most RUSHes are mild; later the hard end becomes common
	var k := lerpf(2.0, 0.6, clampf(float(skips - FIRST) / 150.0, 0.0, 1.0))
	var p := lerpf(POWER_MIN, POWER_MAX, pow(rng.randf(), k))
	return minf(POWER_MAX + LEVER_POWER, p + LEVER_POWER * clampf(lever, 0.0, 1.0))


## Call once per landed skip (after it was scored). perfect = the landing grade, calm = the stone is
## not heavy, blocked = a gust, long flight or its breather is on. Returns the next hop's time factor
## and what happened: "" / "warn" / "start" / "escaped" / "over".
func step(perfect: bool, calm: bool, blocked: bool, skips: int, level: int, lever: float) -> Dictionary:
	var ev := ""
	if active:
		hops += 1
		perfect_run = perfect_run + 1 if perfect else 0
		if perfect_run >= ESCAPE:
			ev = "escaped"
		elif hops >= MAX_HOPS:
			ev = "over"
		if ev != "":
			active = false
			breather = BREATHER.size()
			gap = next_gap(level, lever)
		else:
			return {"factor": 1.0 - power * float(RAMP[hops]), "event": ""}
	if breather > 0:
		var f: float = BREATHER[BREATHER.size() - breather]
		breather -= 1
		return {"factor": f, "event": ev}
	gap -= 1
	if warn:
		warn = false
		if calm and not blocked:
			active = true
			hops = 0
			perfect_run = 0
			power = pick_power(skips, lever)
			return {"factor": 1.0 - power * float(RAMP[0]), "event": "start"}
	if gap <= 0 and calm and not blocked and skips >= first - 1:
		warn = true
		ev = "warn"
	return {"factor": 1.0, "event": ev}
