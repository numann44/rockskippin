extends RefCounted
## Per-map gameplay mix: every map plays the SAME mechanics (wind, LONG, QUICK, the LONG-normal-QUICK
## pattern, RUSH, SPEED UP, FLY), but each has its own mix and flavour of them, so a new map plays
## noticeably differently. No new event types. Morning Lake is today's game (DEFAULT, unchanged).
##
## What makes a map's identity felt: its favourite event is in the director's rotation more often
## (and may come once more per wave), plus presentation (hop arc, wind and RUSH looks, flight length).
## SCORE PARITY RULE (2026-12-15, after real play on 0.1.40 showed per-map tempo and points factors
## moving scores by -31..+33% for the same skips): every map plays the same rhythm, pays the same
## points and has the same event strength. Do not give a map its own tempo, speed, points, LONG/QUICK
## strength, gust length/strength, RUSH power or FLY gauge/bonus/breather: a model of the player
## cannot say how much a slower or faster rhythm helps a real one. tests/map_parity_check.gd plays the
## real game on every map and fails when the same 300 skips pay more than 12% more or less than Lake.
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
	## Feel of the skip itself: tempo = every hop's time x this (slower > 1, faster < 1), speed = how far
	## a hop travels (sliding), points = every skip, flight and RUSH CLEAR pays x this (keeps a map that is
	## harder in one way fair: a faster map pays more, a slower one less)
	"tempo": 1.0,
	"speed": 1.0,
	"points": 1.0,
	## Presentation only (timing and distance stay the same): flight duration, hop arc height
	"flight_time": 2.6,
	"arc": 1.0,
	## Presentation only: where in the hop the arc peaks (0.5 = symmetric). Below 0.5 the stone springs
	## up quickly and comes down over a longer, gentler fall (same hop time, same touchdown moment)
	"arc_peak": 0.5,
	## Presentation only: hop height on a PERFECT / an EARLY or LATE, during a tailwind / headwind
	## [tail, head], the hop after a LONG glide travels this much further, wind and RUSH streak
	## strength, the liquid squirt size during a RUSH
	"perfect_arc": 1.3,
	"near_arc": 1.0,
	"gust_arc": [1.0, 1.0],
	"after_long_speed": 1.0,
	"gust_vis": 0.75,
	"rush_vis": 0.9,
	"rush_squirt": 1.0,
	## Gold speciality: "" or a key of GOLD_LINES
	"gold": "",
	## The WORLDS card line (1-2 words)
	"tag": "CLASSIC",
}

## Only what differs from DEFAULT
const PROFILES := {
	"lake_morning": {},
	## The windy map: wind most of the time; the wind shapes the hop
	"tropical_beach": {
		"rotation": ["gust", "long", "gust", "quick", "gust", "gust", "rush"], "fav": "gust", "share_cap": 0.55,
		"w": {"gust": 2.5, "pattern": 0.0}, "first_wind": true,
		"gust_arc": [0.7, 1.4], "gust_vis": 1.3, "gold": "wind", "tag": "WINDY",
	},
	## Creature-heavy QUICK map: QUICK is most of the breaks, low swampy hops
	"swamp": {
		"rotation": ["quick", "long", "quick", "quick", "gust", "quick", "rush"], "fav": "quick", "share_cap": 0.7,
		"w": {"quick": 3.0, "gust": 0.4}, "arc": 0.65, "gold": "quick", "tag": "CRITTERS",
	},
	## Ice: low, sliding hops and many long glides
	"frozen_lake": {
		"rotation": ["long", "long", "gust", "long", "long", "rush"], "fav": "long", "share_cap": 0.6,
		"w": {"long": 2.0, "quick": 0.6, "pattern": 0.0},
		"arc": 0.7, "after_long_speed": 1.35, "gold": "long", "tag": "LONG GLIDES",
	},
	## Bouncy: springy arcs that pop up fast and float down gently (2026-12-17: lower than before,
	## the old 1.5 x 1.8 PERFECT hop fell too fast to time); the LONG-normal-QUICK pattern from the start
	"candy_land": {
		"rotation": ["pattern", "quick", "pattern", "long", "pattern", "rush"], "fav": "pattern", "share_cap": 0.55,
		"w": {"pattern": 2.5}, "pattern_level": 1, "arc": 1.2, "perfect_arc": 1.5, "near_arc": 0.8, "arc_peak": 0.4,
		"gold": "pattern", "tag": "BOUNCY",
	},
	## Thick chocolate: flat short hops and long, slow-looking flights
	"chocolate_factory": {
		## (its favourite "event" is FLY: a shorter gauge, flights as rewarding as anywhere else)
		"energy_full": 9, "energy_show": 5, "flight_time": 3.6,
		"arc": 0.8, "gold": "fly", "tag": "MORE FLY",
	},
	## Lava: RUSH early and often
	"lava_volcano": {
		"rotation": ["rush", "long", "rush", "quick", "rush", "gust", "rush"], "fav": "rush", "share_cap": 0.7,
		"w": {"rush": 3.0, "pattern": 0.0}, "rush_from": 8, "rush_gap": 10, "rush_gap_late": 10, "rush_cost": 1.0,
		"rush_vis": 1.4, "rush_squirt": 1.7, "gold": "rush", "tag": "RUSH ZONE",
	},
	## Space: no wind, floaty high hops, more LONG and QUICK, long slow flights
	"space": {
		"rotation": ["long", "quick", "quick", "pattern", "long", "rush"], "fav": "long", "share_cap": 0.5,
		"w": {"long": 1.5, "quick": 1.5, "gust": 0.0}, "no_wind": true,

		"arc": 1.4, "flight_time": 4.0, "gold": "distance", "tag": "NO WIND",
	},
}

## Gold speciality lines: label on the game over card, gold per count
const GOLD_LINES := {
	"wind": {"label": "WIND", "per": 1},
	"quick": {"label": "QUICK", "per": 1},
	"long": {"label": "LONG", "per": 1},
	"pattern": {"label": "BOUNCE", "per": 1},
	"fly": {"label": "FLY", "per": 1},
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
	if kind == "distance":
		# Names the meters gone ("DISTANCE 1380 m"); its 250 m steps only set the gold
		return {"label": "%s %d m" % [GOLD_LINES[kind]["label"], count], "count": 0, "gold": n * int(GOLD_LINES[kind]["per"])}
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
