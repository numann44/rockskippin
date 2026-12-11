extends RefCounted
## RUSH: a short stretch of quicker skips worth double points.
## Shared by the game (main.gd) and the simulation (tests/adaptive_sim.gd) so both follow the same rules.
##
## - When a RUSH comes is decided by the event director (scripts/director.gd), which calls request().
## - One hop before it starts the speed streaks turn orange (the warning hop, normal speed).
## - It lasts at most MAX_HOPS skips and ends at once after ESCAPE PERFECTs in a row inside it
##   (escaped: a small bonus). Then BREATHER gives two slightly slower skips.
## - Each RUSH is POWER_MIN..POWER_MAX quicker (eased in and out by RAMP); harder ones get more common
##   as the run goes on.
## - It never starts while the stone is heavy, during a wind gust, a long flight or its breather
##   (it waits until calm), and nothing else (gusts, rhythm breaks) starts during the warning, the
##   RUSH or its breather.
## - Hidden adaptive lever (0..1): the RUSH gets up to LEVER_POWER quicker (the director brings RUSHes
##   a little closer together).

## Skips over which RUSHes grow from mostly mild to often hard
const FIRST := 20
## Skips after FIRST by which the hard end is common (RUSH strength stops growing at FIRST + RAMP_SPAN)
const RAMP_SPAN := 90.0
const MAX_HOPS := 6
const ESCAPE := 3
## (0.1.27: 20% milder, was 0.10..0.20)
const POWER_MIN := 0.08
const POWER_MAX := 0.16
## Share of the power on each RUSH hop (eases in and out)
const RAMP := [0.6, 1.0, 1.0, 1.0, 1.0, 0.7]
const BREATHER := [1.1, 1.05]
const SCORE_MULT := 2
## Escape bonus, times the multiplier
const ESCAPE_BONUS := 8
const LEVER_POWER := 0.03

## True while the hop in the air is a RUSH hop
var active := false
## True while the hop in the air is the warning hop before a RUSH
var warn := false
## RUSH hops landed so far, and PERFECTs in a row inside this RUSH
var hops := 0
var perfect_run := 0
var power := 0.15
var breather := 0
var rng := RandomNumberGenerator.new()
## Per-map RUSH strength (scripts/map_mix.gd "rush_power"), 1.0 = default
var power_scale := 1.0


func reset() -> void:
	active = false
	warn = false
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
func abort() -> void:
	active = false
	warn = false
	breather = 0


## The director starts a RUSH: the next hop is the warning hop, the one after it the first RUSH hop
func request() -> void:
	warn = true


func pick_power(skips: int, lever: float) -> float:
	# Early on most RUSHes are mild; later the hard end becomes common
	var k := lerpf(2.0, 0.6, clampf(float(skips - FIRST) / RAMP_SPAN, 0.0, 1.0))
	var p := lerpf(POWER_MIN, POWER_MAX, pow(rng.randf(), k))
	return minf(POWER_MAX + LEVER_POWER, p + LEVER_POWER * clampf(lever, 0.0, 1.0)) * power_scale


## Call once per landed skip (after it was scored). perfect = the landing grade, calm = the stone is
## not heavy, blocked = a gust, long flight or its breather is on. Returns the next hop's time factor
## and what happened: "" / "start" / "escaped" / "over" / "dropped" (a requested RUSH that could not start).
func step(perfect: bool, calm: bool, blocked: bool, skips: int, lever: float) -> Dictionary:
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
		else:
			return {"factor": 1.0 - power * float(RAMP[hops]), "event": ""}
	if breather > 0:
		var f: float = BREATHER[BREATHER.size() - breather]
		breather -= 1
		return {"factor": f, "event": ev}
	if warn:
		warn = false
		if calm and not blocked:
			active = true
			hops = 0
			perfect_run = 0
			power = pick_power(skips, lever)
			return {"factor": 1.0 - power * float(RAMP[0]), "event": "start"}
		ev = "dropped"
	return {"factor": 1.0, "event": ev}
