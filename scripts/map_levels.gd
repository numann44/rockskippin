extends RefCounted
## Map levels, endless (in the spirit of a racing game's stage checkpoints): a map's level comes from
## the most skips the player has made in ONE run there. Every STEP skips is a new level, with no
## last level, so the bar on the map card always has a next target. Reaching a level for the first
## time pays a small one-time gold reward that grows slowly with the level.
##
## Maps play at different speeds (scripts/map_mix.gd tempo), so a level takes about the same effort
## everywhere: the step is set per map from the skips per run the simulation measures.
## All the numbers live in this file. Shared by the game (main.gd, progress.gd) and the simulations.

## Skips per level on each map (Morning Lake = 10)
const STEP := {
	"lake_morning": 10,
	"tropical_beach": 10,
	"swamp": 10,
	"frozen_lake": 9,
	"candy_land": 10,
	"chocolate_factory": 12,
	"lava_volcano": 9,
	"space": 12,
}

## Gold for reaching level n: BASE_GOLD + n / GOLD_EVERY
const BASE_GOLD := 10
const GOLD_EVERY := 2


static func step(map_id: String) -> int:
	return int(STEP.get(map_id, 10))


## The level a best-run skip count is worth on a map (0 = not yet level 1)
static func level_for(map_id: String, best_skips: int) -> int:
	return maxi(0, best_skips) / step(map_id)


## Skips in one run needed for level n on a map
static func checkpoint(map_id: String, n: int) -> int:
	return n * step(map_id)


static func gold_for_level(n: int) -> int:
	return BASE_GOLD + n / GOLD_EVERY


## Gold for going from level `had` to level `now`
static func gold_between(had: int, now: int) -> int:
	var g := 0
	for n in range(had + 1, now + 1):
		g += gold_for_level(n)
	return g
