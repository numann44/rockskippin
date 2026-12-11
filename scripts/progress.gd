extends RefCounted
## The player's long-term progress, fed by one summary per finished run.
##
## Today it holds the map stars (scripts/stars.gd) and a few lifetime counters. Later goal systems
## (missions and rank, stone mastery, the daily run) read the same run summary and counters and keep
## their own keys in the same save section, so the counting lives in one place.
##
## Run summary (end_run): {"map", "throwable", "score", "skips", "perfects", "flights", "rush_clears"}

const Stars := preload("res://scripts/stars.gd")
const Mastery := preload("res://scripts/mastery.gd")

const SECTION := "progress"

## map id -> stars earned there (0-3), from the skips made there (scripts/stars.gd)
var stars := {}
## map id -> skips made on that map over all real runs (what its stars are earned by)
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

## The run in progress: its map, stars it started with, stars its skips have reached so far
var run_map := ""
var run_had := 0
var run_reached := 0


func stars_on(map_id: String) -> int:
	return int(stars.get(map_id, 0))


## The skip total for a map's next star, or -1 once all three stars are earned
func next_goal(map_id: String) -> int:
	return Stars.next_goal(map_id, stars_on(map_id))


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
	run_had = stars_on(map_id)
	run_reached = run_had


## Called with the run's skips after each landing. Returns the star just reached (1-3), or 0: the
## moment the map's skips so far plus this run's pass a goal. Each star is announced once.
func on_skips(run_skips: int) -> int:
	if run_map == "":
		return 0
	var n := Stars.earned(run_map, skips_on(run_map) + run_skips)
	if n > run_reached:
		run_reached = n
		return n
	return 0


## Stars the current run has earned beyond what the map had (0 when none)
func run_new_stars() -> int:
	return run_reached - run_had


## Ends the run: keeps the stars it reached and adds it to the counters. Returns the payout lines for
## the game over card (scripts/gold.gd format). Test runs (keep = false) show the lines but keep nothing.
func end_run(summary: Dictionary, keep: bool) -> Array:
	var out := []
	var mid := String(summary.get("map", run_map))
	var reached := Stars.earned(mid, skips_on(mid) + int(summary.get("skips", 0)))
	if mid == run_map:
		reached = maxi(reached, run_reached)
	var had := stars_on(mid)
	if reached > had:
		var icons := []
		for i in reached - had:
			icons.append("ui_star_full")
		out.append({"label": "STAR", "count": 0, "gold": Stars.gold_for(mid, had, reached), "icons": icons})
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
		if reached > had:
			stars[mid] = reached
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
	stars = cf.get_value(SECTION, "stars", {})
	map_skips = cf.get_value(SECTION, "map_skips", {})
	# Stars follow the skips made on each map (stars from the old score goals do not carry over)
	for mid in stars.keys():
		stars[mid] = mini(int(stars[mid]), Stars.earned(String(mid), skips_on(String(mid))))
	totals = cf.get_value(SECTION, "totals", {})
	map_runs = cf.get_value(SECTION, "map_runs", {})
	throwable_perfects = cf.get_value(SECTION, "throwable_perfects", {})
	mastery_paid = cf.get_value(SECTION, "mastery_paid", {})
	mastery_look = cf.get_value(SECTION, "mastery_look", {})


func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "stars", stars)
	cf.set_value(SECTION, "map_skips", map_skips)
	cf.set_value(SECTION, "totals", totals)
	cf.set_value(SECTION, "map_runs", map_runs)
	cf.set_value(SECTION, "throwable_perfects", throwable_perfects)
	cf.set_value(SECTION, "mastery_paid", mastery_paid)
	cf.set_value(SECTION, "mastery_look", mastery_look)
