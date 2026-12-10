extends RefCounted
## Map stars: every map has 3 skip goals. Skips made on a map add up over all runs there; when the
## total reaches a goal its star is earned for good, and every star pays a one-time gold reward (the
## third the most). The goals are the same on every map; pricier maps pay more gold.
##
## All the numbers live in this file (tests/stars_sim.gd measures skips per run for them).
## Shared by the game (main.gd), the map cards and the simulation.

## Total skips on a map for star 1, 2, 3 (the same on every map)
const SKIPS := [1000, 6000, 20000]

## map id -> the one-time gold for star 1, 2, 3
const GOLD := {
	"lake_morning": [24, 72, 192],
	"tropical_beach": [24, 72, 192],
	"swamp": [36, 108, 288],
	"frozen_lake": [36, 108, 288],
	"candy_land": [48, 144, 384],
	"chocolate_factory": [48, 144, 384],
	"lava_volcano": [60, 180, 480],
	"space": [60, 180, 480],
}


static func thresholds(_map_id: String) -> Array:
	return SKIPS


static func gold_list(map_id: String) -> Array:
	return GOLD.get(map_id, [])


## How many stars a map's total skips are worth (0-3)
static func earned(map_id: String, total_skips: int) -> int:
	var n := 0
	for t in thresholds(map_id):
		if total_skips >= int(t):
			n += 1
	return n


## Gold for going from `had` stars to `now` stars
static func gold_for(map_id: String, had: int, now: int) -> int:
	var g := 0
	var list := gold_list(map_id)
	for i in range(had, mini(now, list.size())):
		g += int(list[i])
	return g


## The skip total for the next star with `have` stars, or -1 when all are earned
static func next_goal(map_id: String, have: int) -> int:
	var th := thresholds(map_id)
	return int(th[have]) if have < th.size() else -1
