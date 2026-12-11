extends RefCounted
## Per-map gameplay mix: every map plays the SAME mechanics (wind, LONG, QUICK, the LONG-normal-QUICK
## pattern, RUSH, SPEED UP, FLY), but each has its own mix and flavour of them, so a new map plays
## noticeably differently. No new event types. Morning Lake is today's game (DEFAULT, unchanged).
##
## Two things make a map's identity felt:
## - its favourite event is in the director's rotation 2-3 times (and may come once more per wave),
## - a knob that shows every time it comes (longer gusts, longer LONG glides, a shorter FLY gauge...).
## Every map's expected score stays within a few percent of the lake (BEST is one shared record and
## map stars are score goals): tests/map_mix_sim.gd checks that with the real director and rules.
## Onboarding runs always play DEFAULT.
##
## Each map also pays a small gold line for its speciality at game over (GOLD_LINES), next to the
## score gold of scripts/gold.gd.
##
## Shared by the game (main.gd), the director (director.gd apply()) and tests/map_mix_sim.gd.

const DEFAULT := {
	## Director (see director.gd)
	"rotation": ["long", "quick", "gust", "pattern", "rush"],
	"fav": "",
	"w": {},
	"share_cap": 0.4,
	"pattern_level": 3,
	"rush_from": 20,
	"rush_gap": 18,
	"rush_gap_late": 16,
	"rush_cost": 2.0,
	"no_wind": false,
	## A first event of a run that may be wind (normally always LONG or QUICK)
	"first_wind": false,
	## Event strength
	"gust_hops": 5,
	"gust_amp": 1.0,
	"long_f": 1.6,
	"quick_scale": 1.0,
	"qshare": 1.0,
	"rush_power": 1.0,
	## FLY
	"energy_full": 12,
	"energy_show": 6,
	"flight_bonus": 50,
	"breather": 3,
	## Presentation only (timing and distance stay the same): flight duration, hop arc height
	"flight_time": 2.6,
	"arc": 1.0,
	## Gold speciality: "" or a key of GOLD_LINES
	"gold": "",
	## The WORLDS card line (1-2 words)
	"tag": "CLASSIC",
}

## Only what differs from DEFAULT
const PROFILES := {
	"lake_morning": {},
	## The windy map: wind often and long, but each gust softer
	"tropical_beach": {
		"rotation": ["gust", "long", "gust", "quick", "gust", "rush"], "fav": "gust", "share_cap": 0.6,
		"w": {"gust": 3.0, "pattern": 0.3}, "first_wind": true,
		"gust_hops": 6, "gust_amp": 0.72, "gold": "wind", "tag": "WINDY",
	},
	## Creature-heavy QUICK map
	"swamp": {
		"rotation": ["quick", "long", "quick", "gust", "quick", "pattern", "rush"], "fav": "quick", "share_cap": 0.6,
		"w": {"quick": 2.0, "gust": 0.5}, "qshare": 1.7, "quick_scale": 0.95, "gold": "quick", "tag": "CRITTERS",
	},
	## Long glides on the ice
	"frozen_lake": {
		"rotation": ["long", "long", "gust", "long", "quick", "rush"], "fav": "long", "share_cap": 0.6,
		"w": {"long": 2.0, "quick": 0.5}, "long_f": 1.8, "gold": "long", "tag": "LONG GLIDES",
	},
	## Bouncy: the LONG-normal-QUICK pattern from the start
	"candy_land": {
		"rotation": ["pattern", "quick", "pattern", "long", "gust", "rush"], "fav": "pattern", "share_cap": 0.55,
		"w": {"pattern": 3.0}, "pattern_level": 1, "gold": "pattern", "tag": "BOUNCY",
	},
	## The FLY map: a shorter gauge, more (and slower) flights, each worth a little less
	"chocolate_factory": {
		"energy_full": 10, "energy_show": 5, "flight_bonus": 30, "flight_time": 3.2, "gold": "fly", "tag": "MORE FLY",
	},
	## The RUSH map: RUSH early and often, each a little milder
	"lava_volcano": {
		"rotation": ["rush", "long", "rush", "quick", "gust", "rush"], "fav": "rush", "share_cap": 0.6,
		"w": {"rush": 2.0}, "rush_from": 10, "rush_gap": 9, "rush_gap_late": 8, "rush_cost": 1.5, "rush_power": 0.9,
		"gold": "rush", "tag": "RUSH ZONE",
	},
	## No wind in space: deep LONGs, sharper QUICK and RUSH, floaty arcs and long flights
	"space": {
		"rotation": ["long", "quick", "long", "pattern", "rush"], "fav": "long", "share_cap": 0.5,
		"w": {"long": 1.6, "gust": 0.0}, "no_wind": true,
		"long_f": 1.9, "quick_scale": 1.15, "rush_power": 1.2, "breather": 4,
		"flight_time": 3.4, "arc": 1.15, "gold": "distance", "tag": "NO WIND",
	},
}

## Gold speciality lines: label on the game over card, gold per count
const GOLD_LINES := {
	"wind": {"label": "WIND", "per": 1},
	"quick": {"label": "QUICK", "per": 1},
	"long": {"label": "LONG", "per": 1},
	"pattern": {"label": "BOUNCE", "per": 1},
	"fly": {"label": "FLY", "per": 2},
	"rush": {"label": "RUSH CLEAR", "per": 2},
	"distance": {"label": "DISTANCE", "per": 1},
}
## Meters per count of the "distance" line
const DISTANCE_STEP := 250


static func profile(map_id: String) -> Dictionary:
	var p := DEFAULT.duplicate(true)
	var over: Dictionary = PROFILES.get(map_id, {})
	for k in over:
		p[k] = over[k]
	return p


## The map's gold line for a run ({} when it pays nothing). count = what the speciality counts
## (gusts ridden out, PERFECT QUICKs, ..., meters for "distance").
static func gold_line(p: Dictionary, count: int) -> Dictionary:
	var kind := String(p.get("gold", ""))
	if kind == "" or not GOLD_LINES.has(kind):
		return {}
	var n := count / DISTANCE_STEP if kind == "distance" else count
	if n <= 0:
		return {}
	return {"label": String(GOLD_LINES[kind]["label"]), "count": n, "gold": n * int(GOLD_LINES[kind]["per"])}


## The gust ramp for a gust of n hops (eases in and out, as the default 5-hop one)
static func gust_ramp(n: int) -> Array:
	var r := []
	for i in n:
		r.append(0.5 if i == 0 or i == n - 1 else 1.0)
	return r


## A QUICK hop's time with the map's QUICK strength (never under the fair floor of main.gd)
static func quick_time(hop: float, quick: float, scale: float, floor_t: float) -> float:
	return maxf(hop - (hop - quick) * scale, minf(quick, floor_t))
