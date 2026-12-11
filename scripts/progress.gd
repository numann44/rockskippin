extends RefCounted
## The player's long-term progress, fed by one summary per finished run.
##
## Today it holds the map levels (scripts/map_levels.gd) and a few lifetime counters. Later goal systems
## (missions and rank, stone mastery, the daily run) read the same run summary and counters and keep
## their own keys in the same save section, so the counting lives in one place.
##
## Run summary (end_run): {"map", "throwable", "score", "skips", "perfects", "flights", "rush_clears"}

const MapLevels := preload("res://scripts/map_levels.gd")
const Mastery := preload("res://scripts/mastery.gd")

const SECTION := "progress"

## map id -> the most skips made in one real run on that map (what its level comes from)
var map_best_skips := {}
## map id -> the highest map level already paid
var level_paid := {}
## map id -> skips made on that map over all real runs
var map_skips := {}
## Lifetime counters over real runs: runs, skips, perfects, flights, rush_clears
var totals := {}
## map id -> runs played on that map
var map_runs := {}
## throwable id -> PERFECTs landed with it
var throwable_perfects := {}

## throwable id -> highest mastery level already paid (scripts/mastery.gd). PERFECTs counted before
## mastery existed pay their levels on the next run with that throwable.
var mastery_paid := {}
## throwable id -> the mastery look the player picked on the mastery screen (0 = base look). Absent
## means the newest unlocked look; reaching a new level clears the pick so the new look shows.
var mastery_look := {}

## The run in progress: its map, the level it started with, the level its skips have reached so far
var run_map := ""
var run_had := 0
var run_reached := 0


## Most skips in one run on a map (real runs)
func best_skips_on(map_id: String) -> int:
	return int(map_best_skips.get(map_id, 0))


## A map's level (0 until the first checkpoint); it never ends
func level_on(map_id: String) -> int:
	return MapLevels.level_for(map_id, best_skips_on(map_id))


## Skips in one run for a map's next level
func next_goal(map_id: String) -> int:
	return MapLevels.checkpoint(map_id, level_on(map_id) + 1)


## Skips made on a map so far (real runs)
func skips_on(map_id: String) -> int:
	return int(map_skips.get(map_id, 0))


## Mastery level of a throwable (0-5)
func mastery_level(thr_id: String) -> int:
	return Mastery.level(int(throwable_perfects.get(thr_id, 0)))


## The mastery level whose look the throwable shows: the player's pick, else its current level
func look_level(thr_id: String) -> int:
	var lv := mastery_level(thr_id)
	if mastery_look.has(thr_id):
		return clampi(int(mastery_look[thr_id]), 0, lv)
	return lv


## Pick the look of level n (0 = base) for a throwable; picking the current level clears the pick
func pick_look(thr_id: String, n: int) -> void:
	if n >= mastery_level(thr_id):
		mastery_look.erase(thr_id)
	else:
		mastery_look[thr_id] = maxi(0, n)


func start_run(map_id: String) -> void:
	run_map = map_id
	run_had = level_on(map_id)
	run_reached = run_had


## Called with the run's skips after each landing. Returns the new map level at the moment the run
## first passes the map's previous level, or 0. Only that one moment is announced; further levels
## in the same run are counted silently and shown as one jump on the game over card.
func on_skips(run_skips: int) -> int:
	if run_map == "":
		return 0
	var n := MapLevels.level_for(run_map, run_skips)
	if n > run_reached:
		var first := run_reached == run_had
		run_reached = n
		return n if first else 0
	return 0


## Levels the current run has gained on its map (0 when none)
func run_new_levels() -> int:
	return run_reached - run_had


## Ends the run: keeps the stars it reached and adds it to the counters. Returns the payout lines for
## the game over card (scripts/gold.gd format). Test runs (keep = false) show the lines but keep nothing.
func end_run(summary: Dictionary, keep: bool) -> Array:
	var out := []
	var mid := String(summary.get("map", run_map))
	var run_skips := int(summary.get("skips", 0))
	var reached := maxi(level_on(mid), MapLevels.level_for(mid, run_skips))
	var lv_paid := maxi(int(level_paid.get(mid, 0)), level_on(mid))
	if reached > lv_paid:
		var label := "LEVEL %d > %d" % [lv_paid, reached] if lv_paid > 0 else "LEVEL %d" % reached
		# Plain text: a blank badge next to the gold would read as another coin
		out.append({"label": label, "count": 0, "gold": MapLevels.gold_between(lv_paid, reached)})
	# Mastery: levels reached with this throwable (and not paid yet) pay their gold once
	var thr_id := String(summary.get("throwable", ""))
	if thr_id != "":
		var paid := int(mastery_paid.get(thr_id, 0))
		var lv := Mastery.level(int(throwable_perfects.get(thr_id, 0)) + int(summary.get("perfects", 0)))
		if lv > paid:
			out.append({"label": Mastery.title(lv), "count": 0, "gold": Mastery.gold_between(paid, lv),
				"icons": [Mastery.art_id(thr_id, lv)]})
			if keep:
				mastery_paid[thr_id] = lv
				mastery_look.erase(thr_id)
	if keep:
		map_best_skips[mid] = maxi(best_skips_on(mid), run_skips)
		level_paid[mid] = maxi(int(level_paid.get(mid, 0)), reached)
		_add(totals, "runs", 1)
		for k in ["skips", "perfects", "flights", "rush_clears"]:
			_add(totals, k, int(summary.get(k, 0)))
		_add(map_runs, mid, 1)
		_add(map_skips, mid, int(summary.get("skips", 0)))
		var thr := String(summary.get("throwable", ""))
		if thr != "":
			_add(throwable_perfects, thr, int(summary.get("perfects", 0)))
	run_map = ""
	run_had = 0
	run_reached = 0
	return out


func _add(d: Dictionary, key: String, v: int) -> void:
	d[key] = int(d.get(key, 0)) + v


func load_from(cf: ConfigFile) -> void:
	map_best_skips = cf.get_value(SECTION, "map_best_skips", {})
	level_paid = cf.get_value(SECTION, "level_paid", {})
	map_skips = cf.get_value(SECTION, "map_skips", {})
	totals = cf.get_value(SECTION, "totals", {})
	map_runs = cf.get_value(SECTION, "map_runs", {})
	throwable_perfects = cf.get_value(SECTION, "throwable_perfects", {})
	mastery_paid = cf.get_value(SECTION, "mastery_paid", {})
	mastery_look = cf.get_value(SECTION, "mastery_look", {})


func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "map_best_skips", map_best_skips)
	cf.set_value(SECTION, "level_paid", level_paid)
	# Map stars were replaced by map levels; the gold they paid stays
	if cf.has_section_key(SECTION, "stars"):
		cf.erase_section_key(SECTION, "stars")
	cf.set_value(SECTION, "map_skips", map_skips)
	cf.set_value(SECTION, "totals", totals)
	cf.set_value(SECTION, "map_runs", map_runs)
	cf.set_value(SECTION, "throwable_perfects", throwable_perfects)
	cf.set_value(SECTION, "mastery_paid", mastery_paid)
	cf.set_value(SECTION, "mastery_look", mastery_look)
