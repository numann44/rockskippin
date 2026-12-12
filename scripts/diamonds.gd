extends RefCounted
## Diamonds: the scarce second currency. They are spent ONLY on a revive (CONTINUE? after the stone
## sinks); stones and maps stay gold only. Also here: the daily login reward (a 7-day cycle) and
## the x2 gold button's daily uses, since all three reset with the day like the daily missions.
## All the numbers live at the top. Shared by the game (main.gd) and the simulations.

const SECTION := "diamonds"

# ------------------------------------------------------------------ tuning (all numbers here)

## Diamonds on the first launch (also given once to players who had the game before diamonds)
const START := 10
## Diamonds for one revive
const REVIVE_COST := 10
## A revive is offered only when the run's score is at least this share of BEST, and never under
## REVIVE_MIN (so a short or early run just ends as before). Once per run.
const REVIVE_BEST_SHARE := 0.5
const REVIVE_MIN := 300
## Seconds the CONTINUE? choice waits before the run ends by itself
const REVIVE_WAIT := 5.0
## Every RANK_EVERY-th rank pays RANK diamonds (with the rank's gold)
const RANK_EVERY := 5
const RANK := 2
## A throwable reaching MASTER, a map's album completed, a legendary creature found
const MASTER := 5
const ALBUM_MAP := 5
const LEGENDARY := 2
## Daily login: a 7-day cycle that repeats; a missed day never resets it, the next open just takes
## the next day of the cycle. Each day pays gold or diamonds.
const LOGIN := [
	{"gold": 50}, {"dia": 1}, {"gold": 75}, {"dia": 1}, {"gold": 100}, {"dia": 2}, {"dia": 5},
]
## x2 gold on the game over card: doubles the run's SCORE gold, ad only, this many times a day,
## and only when that gold is at least X2_MIN_GOLD
const X2_PER_DAY := 3
const X2_MIN_GOLD := 40

# ------------------------------------------------------------------ state (saved)

var count := 0
## START was given (old saves get it once on their first launch with diamonds)
var started := false
## Next day of the login cycle (0..6) and the date of the last claim
var login_step := 0
var login_date := ""
## x2 uses on x2_date
var x2_date := ""
var x2_used := 0


## The first launch with diamonds: START once
func ensure_start() -> void:
	if not started:
		started = true
		count += START


func can_spend(n: int) -> bool:
	return count >= n


func spend(n: int) -> bool:
	if count < n:
		return false
	count -= n
	return true


func add(n: int) -> void:
	count += maxi(0, n)


# ------------------------------------------------------------------ revive

static func revive_ok(score: int, best: int) -> bool:
	return score >= maxi(REVIVE_MIN, int(ceil(best * REVIVE_BEST_SHARE)))


# ------------------------------------------------------------------ rank / album / creatures

## Diamonds for reaching rank r (0 when r is not a RANK_EVERY-th rank)
static func for_rank(r: int) -> int:
	return RANK if r > 0 and r % RANK_EVERY == 0 else 0


# ------------------------------------------------------------------ daily login

func can_claim_login(today: String) -> bool:
	return login_date != today


## Today's login reward without taking it: {"gold": n} or {"dia": n}, with "day" (1..7)
func login_today() -> Dictionary:
	var r: Dictionary = (LOGIN[login_step] as Dictionary).duplicate()
	r["day"] = login_step + 1
	return r


## Takes today's login reward once a day. Diamonds go straight on the count; gold is returned for
## the game to add. Returns {} when already claimed today.
func claim_login(today: String) -> Dictionary:
	if not can_claim_login(today):
		return {}
	var r := login_today()
	count += int(r.get("dia", 0))
	login_step = (login_step + 1) % LOGIN.size()
	login_date = today
	return r


# ------------------------------------------------------------------ x2 gold

func x2_left(today: String) -> int:
	return X2_PER_DAY - (x2_used if x2_date == today else 0)


func can_x2(today: String, run_gold: int) -> bool:
	return run_gold >= X2_MIN_GOLD and x2_left(today) > 0


func use_x2(today: String) -> void:
	if x2_date != today:
		x2_date = today
		x2_used = 0
	x2_used += 1


# ------------------------------------------------------------------ save

func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "count", count)
	cf.set_value(SECTION, "started", started)
	cf.set_value(SECTION, "login_step", login_step)
	cf.set_value(SECTION, "login_date", login_date)
	cf.set_value(SECTION, "x2_date", x2_date)
	cf.set_value(SECTION, "x2_used", x2_used)


func load_from(cf: ConfigFile) -> void:
	count = int(cf.get_value(SECTION, "count", 0))
	started = bool(cf.get_value(SECTION, "started", false))
	login_step = clampi(int(cf.get_value(SECTION, "login_step", 0)), 0, LOGIN.size() - 1)
	login_date = String(cf.get_value(SECTION, "login_date", ""))
	x2_date = String(cf.get_value(SECTION, "x2_date", ""))
	x2_used = int(cf.get_value(SECTION, "x2_used", 0))
