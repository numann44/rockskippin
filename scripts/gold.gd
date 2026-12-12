extends RefCounted
## Gold: the player's currency for unlocking throwables and maps. It is never picked up on the path;
## every run pays out at its end. The game over card lists the non-zero lines and a total.
##
## Shared by the game (main.gd) and the economy simulations (tests/gold_sim.gd, tests/economy_sim.gd).
##
## - SCORE: the run's gold comes from its score, in bands that pay less per point the higher the
##   score goes (first 500 points 1 gold per 10, up to 2000 1 per 35, above that 1 per 70), so a
##   short run still pays something and a long run pays more without running away. PERFECT, RUSH
##   and FLY already raise the score, so they are not paid again on their own.
## - NEW BEST: a big one-off for beating the record (records are rare and paced by the hidden
##   adaptive system, so this can be generous without breaking the prices)

## [score up to, points per gold] from low to high; the last band has no top
const SCORE_BANDS := [[500, 10.0], [2000, 35.0], [1000000000, 70.0]]
const MIN_RUN_GOLD := 2
const NEW_BEST := 25


## Gold for a run's score (without NEW BEST).
static func for_score(score: int) -> int:
	var g := 0.0
	var lo := 0.0
	for b in SCORE_BANDS:
		var top := float(b[0])
		if float(score) > lo:
			g += (minf(float(score), top) - lo) / float(b[1])
		lo = top
	return maxi(MIN_RUN_GOLD, roundi(g))


## The lines of a run's payout, only the ones that are worth something, in display order.
## run: {"score", "new_best"}. Each line: {"label", "count", "gold"}.
static func breakdown(run: Dictionary) -> Array:
	var out := []
	out.append({"label": "SCORE", "count": 0, "gold": for_score(int(run.get("score", 0)))})
	if bool(run.get("new_best", false)):
		out.append({"label": "NEW BEST", "count": 0, "gold": NEW_BEST})
	return out


static func total(lines: Array) -> int:
	var t := 0
	for l in lines:
		t += int(l["gold"])
	return t
