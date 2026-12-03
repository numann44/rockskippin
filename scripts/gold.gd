extends RefCounted
## Gold: the player's currency for unlocking throwables. It is never picked up on the path; every run
## pays out at its end, from how the run went. The game over card lists the non-zero lines and a total.
##
## Shared by the game (main.gd) and the economy simulation (tests/gold_sim.gd).
##
## - SKIPS: a little for every run, so even a short one gives something
## - PERFECT: the main income, so playing well pays far more than playing a lot
## - RUSH: each RUSH cleared (3 PERFECTs in a row inside it)
## - FLY: each long flight; the coins tick in one by one while the stone is in the air
## - NEW BEST: a big one-off for beating the record (records are rare and paced by the hidden
##   adaptive system, so this can be generous without breaking the prices)

const SKIPS_PER_GOLD := 5
const MIN_SKIP_GOLD := 2
const PER_PERFECT := 1
const PER_RUSH := 5
const PER_FLIGHT := 5
const NEW_BEST := 50


## The lines of a run's payout, only the ones that are worth something, in display order.
## run: {"skips", "perfects", "rush_clears", "flights", "new_best"}. Each line: {"label", "count", "gold"}.
static func breakdown(run: Dictionary) -> Array:
	var out := []
	var skips := int(run.get("skips", 0))
	var perfects := int(run.get("perfects", 0))
	var rushes := int(run.get("rush_clears", 0))
	var flights := int(run.get("flights", 0))
	out.append({"label": "SKIPS", "count": skips, "gold": maxi(MIN_SKIP_GOLD, skips / SKIPS_PER_GOLD)})
	if perfects > 0:
		out.append({"label": "PERFECT", "count": perfects, "gold": perfects * PER_PERFECT})
	if flights > 0:
		out.append({"label": "FLY", "count": flights, "gold": flights * PER_FLIGHT})
	if rushes > 0:
		out.append({"label": "RUSH", "count": rushes, "gold": rushes * PER_RUSH})
	if bool(run.get("new_best", false)):
		out.append({"label": "NEW BEST", "count": 0, "gold": NEW_BEST})
	return out


static func total(lines: Array) -> int:
	var t := 0
	for l in lines:
		t += int(l["gold"])
	return t
