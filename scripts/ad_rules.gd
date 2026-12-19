extends RefCounted
## When an interstitial (full-screen ad) may show after a game over. Pure rules plus the little
## state they need, saved with the game; scripts/ads.gd only shows what this allows. Rules
## (user decisions 2026-12-12, changed 2026-12-18):
##   - two conditions: at least GAME_OVERS_PER_AD game overs since the last interstitial AND at
##     least GAP_AFTER_ANY seconds since the last full-screen ad of any kind (interstitial, revive,
##     x2, free diamonds). Once 3+ game overs have passed, the ad comes at the first game over
##     where the gap holds too (the count keeps going while it waits); never mid-run
##   - never in the first FREE_RUNS runs (the install-day rule and the daily maximum are gone)
##   - never on a NEW BEST card
##   - never with NO ADS bought (checked by the caller: Shop.interstitials_allowed)
## Offline or no ad loaded: nothing shows and the count waits (scripts/ads.gd).

const SECTION := "ads"

const GAME_OVERS_PER_AD := 3
const FREE_RUNS := 5
const GAP_AFTER_ANY := 120.0

# ------------------------------------------------------------------ state (saved)

## The day the game was first played (YYYY-MM-DD); set on the first load (no rule uses it now)
var first_day := ""
## Game overs counted since the last interstitial
var since_ad := 0
## Real runs ended so far (for FREE_RUNS)
var runs := 0
## Unix time of the last full-screen ad of any kind (interstitial or rewarded)
var last_full_at := 0.0
var day := ""
var today_count := 0


func ensure_first_day(today: String) -> void:
	if first_day == "":
		first_day = today


## A real run ended: count it (call once per game over card, before asking should_show)
func note_game_over() -> void:
	runs += 1
	since_ad += 1


## A rewarded ad was watched (or any full-screen ad closed) at `now` (unix seconds)
func note_full_screen(now: float) -> void:
	last_full_at = now


## True when this game over card's exit may show an interstitial
func should_show(today: String, now: float, new_best: bool) -> bool:
	if since_ad < GAME_OVERS_PER_AD:
		return false
	if runs <= FREE_RUNS:
		return false
	if new_best:
		return false
	if last_full_at > 0.0 and now - last_full_at < GAP_AFTER_ANY:
		return false
	return true


## The interstitial really showed: the count starts over
func note_interstitial(today: String, now: float) -> void:
	since_ad = 0
	last_full_at = now
	if day != today:
		day = today
		today_count = 0
	today_count += 1


# ------------------------------------------------------------------ save

func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "first_day", first_day)
	cf.set_value(SECTION, "since_ad", since_ad)
	cf.set_value(SECTION, "runs", runs)
	cf.set_value(SECTION, "last_full_at", last_full_at)
	cf.set_value(SECTION, "day", day)
	cf.set_value(SECTION, "today_count", today_count)


func load_from(cf: ConfigFile) -> void:
	first_day = String(cf.get_value(SECTION, "first_day", ""))
	since_ad = int(cf.get_value(SECTION, "since_ad", 0))
	runs = int(cf.get_value(SECTION, "runs", 0))
	last_full_at = float(cf.get_value(SECTION, "last_full_at", 0.0))
	day = String(cf.get_value(SECTION, "day", ""))
	today_count = int(cf.get_value(SECTION, "today_count", 0))
