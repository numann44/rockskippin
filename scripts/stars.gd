extends RefCounted
## Map stars: every map has 3 fixed score goals. A single run on that map that reaches a goal earns
## its star for good, and every star pays a one-time gold reward (the third the most).
##
## All the numbers live in this file (tests/stars_sim.gd checks them against the gold economy).
## Shared by the game (main.gd), the map cards and the simulation.

## map id -> score goals for star 1, 2, 3 and the one-time gold for each star
const MAPS := {
	"lake_morning": {"goals": [250, 1800, 3500], "gold": [24, 72, 192]},
	"tropical_beach": {"goals": [300, 2000, 3700], "gold": [24, 72, 192]},
	"swamp": {"goals": [900, 2400, 3900], "gold": [36, 108, 288]},
	"frozen_lake": {"goals": [1100, 2600, 4200], "gold": [36, 108, 288]},
	"candy_land": {"goals": [1300, 2800, 4400], "gold": [48, 144, 384]},
	"chocolate_factory": {"goals": [1400, 3000, 4500], "gold": [48, 144, 384]},
	"lava_volcano": {"goals": [1500, 3200, 4800], "gold": [60, 180, 480]},
	"space": {"goals": [1600, 3400, 5000], "gold": [60, 180, 480]},
}


static func thresholds(map_id: String) -> Array:
	return MAPS.get(map_id, {}).get("goals", [])


static func gold_list(map_id: String) -> Array:
	return MAPS.get(map_id, {}).get("gold", [])


## How many stars a score is worth on a map (0-3)
static func earned(map_id: String, score: int) -> int:
	var n := 0
	for t in thresholds(map_id):
		if score >= int(t):
			n += 1
	return n


## Gold for going from `had` stars to `now` stars
static func gold_for(map_id: String, had: int, now: int) -> int:
	var g := 0
	var list := gold_list(map_id)
	for i in range(had, mini(now, list.size())):
		g += int(list[i])
	return g


## The next goal to beat with `have` stars, or -1 when all are earned
static func next_goal(map_id: String, have: int) -> int:
	var th := thresholds(map_id)
	return int(th[have]) if have < th.size() else -1
