extends RefCounted
## Daily missions and rank.
##
## Every day (the device's local date) the player gets 3 missions, one per slot:
## - general: a run goal for any map and throwable (distance, score, PERFECT streak, FLY, RUSH ...)
## - throwable: a goal with one throwable the player owns
## - map: a goal on one map the player owns
## They come from the hand-written TEMPLATES below. The numbers are fitted to the player: a "run"
## mission asks for what the player's recent runs reach a bit more often than not (a percentile of
## the last HISTORY runs), a "day" mission for about DAY_RUNS runs' worth of something. New players
## (fewer than MIN_HISTORY runs) get each template's "start" number. A mission never asks for a
## throwable or map the player does not own, never for a mechanic they have not met yet, never for
## the same template as the day before, and never for something that hurts a record run.
##
## A finished mission's gold waits on the missions screen until the player taps COLLECT (the menu's
## MISSIONS button shows a red mark meanwhile); finishing all 3 in a day adds a bonus, collected the
## same way. The rank counts collected missions: every MISSIONS_PER_RANK raise it by 1, and the rank
## gold comes with the COLLECT tap that reaches it. Rewards left uncollected at the next day's refresh
## are paid then (auto_granted), so nothing is lost. Unfinished missions are replaced at the refresh. The first swap of the day is free,
## later ones cost SWAP_PRICES.
##
## Every tuning number lives at the top of this file. Shared by the game (main.gd), the missions
## screen and the simulation (tests/missions_sim.gd).

const Num := preload("res://scripts/num.gd")
const Throwables := preload("res://scripts/throwables.gd")
const Themes := preload("res://scripts/themes.gd")

const SECTION := "missions"

# ------------------------------------------------------------------ tuning (all numbers here)

const SLOTS := ["general", "throwable", "map"]
## Gold for finishing a mission, per slot
const GOLD := {"general": 25, "throwable": 25, "map": 25}
## How much more often a low-mastery throwable is picked, per level below MASTER (see _pick_thr)
const MASTERY_TILT := 0.15
## Gold for finishing all 3 missions of a day (0 = no all-3 bonus: removed in 0.1.37, the line and
## its COLLECT are hidden)
const ALL_DONE_BONUS := 0
## Price of the 1st, 2nd, 3rd ... swap of a day (the last one repeats)
const SWAP_PRICES := [0, 20, 40, 80]
## Finished missions per rank
const MISSIONS_PER_RANK := 3
## Gold for reaching rank r: RANK_GOLD_BASE + RANK_GOLD_PER * r, at most RANK_GOLD_MAX
## (flat since 0.1.33: run gold now follows the score, see tests/economy_sim.gd)
const RANK_GOLD_BASE := 15
const RANK_GOLD_PER := 0
const RANK_GOLD_MAX := 100
## Rank titles: the title holds from its rank on
const TITLES := [
	[1, "PEBBLE"], [5, "RIPPLE"], [10, "SKIPPER"], [20, "SPLASHER"], [35, "WAVE RIDER"],
	[50, "TIDE MASTER"], [75, "STORM SKIPPER"], [100, "LEGEND"],
]
## Recent real runs kept to fit the numbers, and how many are needed before fitting starts
const HISTORY := 15
const MIN_HISTORY := 5
## A "day" mission asks for about this many average runs' worth
const DAY_RUNS := 9.0
## HARD missions: about one day in HARD_EVERY one of the throwable/map missions is HARD (never the
## general one, so an easy mission is there every day). Only "run" missions can be HARD (a skill
## test in one run; day totals only take more playing): it asks for the HARD_PCT percentile of
## recent runs, and at least HARD_MIN x the normal number. Gold x HARD_GOLD.
const HARD_EVERY := 3
const HARD_PCT := 0.92
const HARD_MIN := 1.25
const HARD_GOLD := 2
## DIAMOND mission: a 4th, bigger one-day mission, every day (LONG_GAP: days without one after a
## diamond day; [0, 0] = every day). It lasts that day only (gone at the daily reset;
## finished but not collected, its diamonds are paid then), cannot be swapped, counts every real run
## (any throwable, any map) and asks for about LONG_RUNS of the player's average runs: a day's
## play. Pays LONG_DIAMONDS on COLLECT. Only once there are MIN_HISTORY runs.
const LONG_RUNS := 14.0
## ... and always at least LONG_OVER x any daily mission of the same kind shown that day
const LONG_OVER := 1.5
const LONG_DIAMONDS := 2
const LONG_GAP := [0, 0]
const LONG_TEMPLATES := [
	{"id": "l_skips", "stat": "skips", "text": "Skip {n} times today", "lo": 200, "step": 25},
	{"id": "l_perfects", "stat": "perfects", "text": "{n} PERFECT today", "lo": 80, "step": 10},
	{"id": "l_meters", "stat": "meters", "text": "Skip {n} m today", "lo": 1000, "step": 250},
	{"id": "l_creatures", "stat": "creatures", "text": "Pass {n} creatures today", "lo": 15, "step": 5, "needs": "seen"},
	{"id": "l_fly", "stat": "flights", "text": "FLY {n} times today", "lo": 5, "step": 1, "needs": "fly"},
]
## The run numbers kept in the history (main.gd _mission_stats gives them)
const STATS := ["meters", "score", "perfects", "streak", "flights", "rush_clears", "skips", "x5_skips",
	"clean_start", "creatures"]

## Mission templates.
## slot: general / throwable / map. stat: what counts (meters, score, perfects, streak, flights,
## rush_clears). scope: "run" = reached in one run, "day" = summed over the day's runs.
## start: the number for a new player; lo / hi: limits; step: rounding; pct: the percentile of the
## player's recent runs a "run" mission asks for. needs: a mechanic the player must have done once
## ("fly", "rush"), or "seen" = the stat was above 0 in at least 3 recent runs. fixed: always this
## number (never HARD). Text: {n} number, {thr} throwable name, {map} map name.
const TEMPLATES := [
	# general
	{"id": "g_meters", "slot": "general", "stat": "meters", "scope": "run", "text": "Reach {n} m", "start": 150, "lo": 150, "hi": 6000, "step": 50, "pct": 0.9},
	{"id": "g_score", "slot": "general", "stat": "score", "scope": "run", "text": "Score {n}", "start": 100, "lo": 100, "hi": 20000, "step": 50, "pct": 0.9},
	{"id": "g_streak", "slot": "general", "stat": "streak", "scope": "run", "text": "{n} PERFECT in a row", "start": 8, "lo": 8, "hi": 120, "step": 2, "pct": 0.9},
	{"id": "g_perfects", "slot": "general", "stat": "perfects", "scope": "run", "text": "{n} PERFECT in one run", "start": 15, "lo": 15, "hi": 250, "step": 5, "pct": 0.9},
	{"id": "g_fly", "slot": "general", "stat": "flights", "scope": "run", "text": "FLY {n} times in one run", "start": 1, "lo": 1, "hi": 6, "step": 1, "pct": 0.9, "needs": "fly"},
	{"id": "g_rush", "slot": "general", "stat": "rush_clears", "scope": "run", "text": "Clear {n} RUSH in one run", "start": 1, "lo": 1, "hi": 4, "step": 1, "pct": 0.9, "needs": "rush"},
	{"id": "g_day_perfects", "slot": "general", "stat": "perfects", "scope": "day", "text": "{n} PERFECT today", "start": 40, "lo": 40, "hi": 600, "step": 10},
	{"id": "g_day_meters", "slot": "general", "stat": "meters", "scope": "day", "text": "Skip {n} m today", "start": 400, "lo": 400, "hi": 20000, "step": 100},
	{"id": "g_skips", "slot": "general", "stat": "skips", "scope": "run", "text": "{n} skips in one run", "start": 25, "lo": 25, "hi": 400, "step": 5, "pct": 0.9},
	{"id": "g_x5", "slot": "general", "stat": "x5_skips", "scope": "run", "text": "Stay at x5 for {n} skips", "start": 3, "lo": 3, "hi": 150, "step": 1, "pct": 0.9, "needs": "seen"},
	{"id": "g_clean", "slot": "general", "stat": "clean_start", "scope": "run", "text": "First {n} skips all PERFECT", "start": 4, "lo": 4, "hi": 40, "step": 1, "pct": 0.9},
	{"id": "g_day_creatures", "slot": "general", "stat": "creatures", "scope": "day", "text": "Pass {n} creatures today", "start": 8, "lo": 8, "hi": 300, "step": 1, "needs": "seen"},
	# throwable
	{"id": "t_meters", "slot": "throwable", "stat": "meters", "scope": "run", "text": "Reach {n} m with {thr}", "start": 120, "lo": 100, "hi": 5000, "step": 50, "pct": 0.9},
	{"id": "t_score", "slot": "throwable", "stat": "score", "scope": "run", "text": "Score {n} with {thr}", "start": 80, "lo": 50, "hi": 15000, "step": 50, "pct": 0.9},
	{"id": "t_perfects", "slot": "throwable", "stat": "perfects", "scope": "run", "text": "{n} PERFECT in one run with {thr}", "start": 12, "lo": 10, "hi": 200, "step": 5, "pct": 0.9},
	{"id": "t_day_perfects", "slot": "throwable", "stat": "perfects", "scope": "day", "text": "{n} PERFECT with {thr} today", "start": 30, "lo": 30, "hi": 500, "step": 10},
	{"id": "t_day_fly", "slot": "throwable", "stat": "flights", "scope": "day", "text": "FLY {n} times with {thr} today", "start": 2, "lo": 2, "hi": 12, "step": 1, "needs": "fly"},
	{"id": "t_streak", "slot": "throwable", "stat": "streak", "scope": "run", "text": "{n} PERFECT in a row with {thr}", "start": 6, "lo": 6, "hi": 100, "step": 2, "pct": 0.9},
	{"id": "t_day_runs", "slot": "throwable", "stat": "runs", "scope": "day", "text": "Play {n} runs with {thr} today", "start": 3, "lo": 3, "hi": 3, "step": 1, "fixed": 3},
	# map
	{"id": "m_meters", "slot": "map", "stat": "meters", "scope": "run", "text": "Reach {n} m at {map}", "start": 120, "lo": 100, "hi": 5000, "step": 50, "pct": 0.9},
	{"id": "m_score", "slot": "map", "stat": "score", "scope": "run", "text": "Score {n} at {map}", "start": 80, "lo": 50, "hi": 15000, "step": 50, "pct": 0.9},
	{"id": "m_streak", "slot": "map", "stat": "streak", "scope": "run", "text": "{n} PERFECT in a row at {map}", "start": 6, "lo": 6, "hi": 100, "step": 2, "pct": 0.9},
	{"id": "m_day_perfects", "slot": "map", "stat": "perfects", "scope": "day", "text": "{n} PERFECT at {map} today", "start": 30, "lo": 30, "hi": 500, "step": 10},
	{"id": "m_day_meters", "slot": "map", "stat": "meters", "scope": "day", "text": "Skip {n} m at {map} today", "start": 300, "lo": 300, "hi": 16000, "step": 100},
	{"id": "m_day_skips", "slot": "map", "stat": "skips", "scope": "day", "text": "Skip {n} times at {map} today", "start": 60, "lo": 60, "hi": 2000, "step": 10},
	{"id": "m_creatures", "slot": "map", "stat": "creatures", "scope": "run", "text": "Pass {n} creatures at {map}", "start": 3, "lo": 3, "hi": 100, "step": 1, "pct": 0.9, "needs": "seen"},
	{"id": "m_day_rush", "slot": "map", "stat": "rush_clears", "scope": "day", "text": "Clear {n} RUSH at {map} today", "start": 1, "lo": 1, "hi": 6, "step": 1, "needs": "rush"},
]

# ------------------------------------------------------------------ state (saved)

## The day the missions belong to ("YYYY-MM-DD", local time)
var day := ""
## Today's missions, one per slot: {"tpl", "target", "thr", "map", "have", "done", "paid"}
var list := []
## Template ids of the day before (no back-to-back repeats)
var prev_ids := []
var swaps_today := 0
## Finished missions over all time (the rank comes from this)
var done_total := 0
## Recent real runs: {"meters", "score", "perfects", "streak", "flights", "rush_clears"}
var history := []
## The last day the missions screen opened by itself
var auto_opened := ""
## Per-save salt, so two players do not get the same missions on the same day
var salt := 0
## Whether today's all-3 bonus was collected
var all_paid := false
## The DIAMOND mission: {"tpl", "target", "have", "done", "paid"}, empty when there is none
var long := {}
## Day refreshes still to wait before the next DIAMOND mission, and the last one's template
var long_wait := 0
var long_last := ""
## Diamonds of a finished DIAMOND mission left uncollected, paid at the daily reset (main adds them)
var auto_dia := 0
## Gold of rewards that were still waiting when the day refreshed (the game adds it, then zeroes it)
var auto_granted := 0

## Live run: map, throwable, and the missions this run finished (indices into list)
var run_map := ""
var run_thr := ""
var run_done := []

var rng := RandomNumberGenerator.new()


# ------------------------------------------------------------------ day and generation

static func today() -> String:
	return Time.get_date_string_from_system()


## Makes sure the missions belong to `date`; on a new day it builds 3 new ones. Returns true when
## it refreshed. ctx: {"throwables": [owned ids], "maps": [owned ids], "met": {"fly": bool, "rush": bool}}
func ensure_day(date: String, ctx: Dictionary) -> bool:
	# Same day, or a day dated after `date` (the phone's date was moved back): keep the list
	if day >= date and list.size() == SLOTS.size():
		_drop_locked(ctx)
		return false
	if salt == 0:
		var r := RandomNumberGenerator.new()
		r.randomize()
		salt = r.randi_range(1, 1 << 30)
	# Rewards still waiting from the old day are paid now, nothing is lost
	for i in list.size():
		if can_collect(i):
			auto_granted += int(collect(i)["gold"])
	if can_collect_bonus():
		auto_granted += collect_bonus()
	prev_ids = []
	for m in list:
		prev_ids.append(String(m["tpl"]))
	day = date
	swaps_today = 0
	all_paid = false
	rng.seed = hash("%s/%d" % [date, salt])
	list = []
	var hard_slot := -1
	if rng.randi_range(1, HARD_EVERY) == 1:
		hard_slot = rng.randi_range(1, SLOTS.size() - 1)
	# The HARD one is picked first (it has the fewest templates to choose from), the others avoid its stat
	var made := {}
	if hard_slot >= 0:
		made[hard_slot] = _make(SLOTS[hard_slot], ctx, [], [], true)
	for i in SLOTS.size():
		if not made.has(i):
			var used := []
			for k in made:
				used.append(String(template(made[k])["stat"]))
			made[i] = _make(SLOTS[i], ctx, used)
	for i in SLOTS.size():
		list.append(made[i])
	# After the daily 3, so the DIAMOND mission can be sized above them
	_long_day(ctx)
	return true


## A mission still open that asks for a throwable or a map the player does not own (an old save,
## or a test run that had everything open) is quietly rebuilt for that slot, free of charge.
func _drop_locked(ctx: Dictionary) -> void:
	var thrs: Array = ctx.get("throwables", ["stone_classic"])
	var maps: Array = ctx.get("maps", ["lake_morning"])
	for i in list.size():
		var m: Dictionary = list[i]
		if bool(m["done"]):
			continue
		var bad := (String(m["thr"]) != "" and not (String(m["thr"]) in thrs)) \
			or (String(m["map"]) != "" and not (String(m["map"]) in maps))
		if bad:
			var others := []
			for j in list.size():
				if j != i:
					others.append(String(template(list[j])["stat"]))
			list[i] = _make(String(template(m)["slot"]), ctx, others, [], bool(m.get("hard", false)))


func _used_stats() -> Array:
	var out := []
	for m in list:
		out.append(String(template(m)["stat"]))
	return out


## Builds one mission for a slot; avoids the stats already used today and yesterday's templates
func _make(slot: String, ctx: Dictionary, avoid_stats: Array, avoid_ids: Array = [], hard := false) -> Dictionary:
	var met: Dictionary = ctx.get("met", {})
	var pool := []
	# Rules loosen only when nothing fits: first a repeat from yesterday, then a stat used twice
	for level in 3:
		for t in TEMPLATES:
			if t["slot"] != slot:
				continue
			var need := String(t.get("needs", ""))
			if need == "seen":
				if not _seen(String(t["stat"])):
					continue
			elif need != "" and not bool(met.get(need, false)):
				continue
			if hard and String(t["scope"]) != "run":
				continue
			if String(t["id"]) in avoid_ids:
				continue
			if level < 1 and String(t["id"]) in prev_ids:
				continue
			if level < 2 and String(t["stat"]) in avoid_stats:
				continue
			pool.append(t)
		if not pool.is_empty():
			break
	var t: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	var m := {"tpl": t["id"], "target": target_for(t, hard), "thr": "", "map": "", "have": 0, "done": false, "paid": false}
	if hard:
		m["hard"] = true
	if slot == "throwable":
		m["thr"] = _pick_thr(ctx.get("throwables", ["stone_classic"]), ctx.get("mastery", {}))
	elif slot == "map":
		m["map"] = _pick(ctx.get("maps", ["lake_morning"]))
	return m


## A throwable for a mission: ones with a low mastery level come up a little more often (a level 0
## one about 1.75x as often as a MASTER one), so the missions lead back to throwables used less.
func _pick_thr(ids: Array, mastery: Dictionary) -> String:
	if ids.is_empty() or mastery.is_empty():
		return _pick(ids)
	var total := 0.0
	var w := []
	for id in ids:
		var x := 1.0 + MASTERY_TILT * (5 - clampi(int(mastery.get(id, 0)), 0, 5))
		w.append(x)
		total += x
	var r := rng.randf() * total
	for i in ids.size():
		r -= float(w[i])
		if r <= 0.0:
			return String(ids[i])
	return String(ids[ids.size() - 1])


func _pick(ids: Array) -> String:
	if ids.is_empty():
		return ""
	return String(ids[rng.randi_range(0, ids.size() - 1)])


## The number a template asks of this player now
func target_for(t: Dictionary, hard := false) -> int:
	if t.has("fixed"):
		return int(t["fixed"])
	var stat := String(t["stat"])
	var v := float(t["start"])
	if hard:
		v *= HARD_MIN + 0.25
	if history.size() >= MIN_HISTORY:
		var vals := []
		for h in history:
			vals.append(float(h.get(stat, 0)))
		vals.sort()
		if String(t["scope"]) == "day":
			var sum := 0.0
			for x in vals:
				sum += x
			v = sum / vals.size() * DAY_RUNS
		else:
			var i := clampi(int(round(float(t["pct"]) * (vals.size() - 1))), 0, vals.size() - 1)
			v = vals[i]
			if hard:
				var j := clampi(int(round(HARD_PCT * (vals.size() - 1))), 0, vals.size() - 1)
				v = maxf(vals[j], v * HARD_MIN)
	var step := int(t["step"])
	var n := int(round(v / step)) * step
	var lo := int(t["lo"])
	if hard:
		# A HARD one never sits at the bottom limit the normal one may use
		lo = int(ceil(lo * HARD_MIN / step)) * step
	return clampi(n, lo, int(t["hi"]) if not hard else maxi(int(t["hi"]), lo))


## True when the stat was above 0 in at least 3 of the recent runs (x5, creatures ...)
func _seen(stat: String) -> bool:
	var n := 0
	for h in history:
		if int(h.get(stat, 0)) > 0:
			n += 1
	return n >= 3


static func template(m: Dictionary) -> Dictionary:
	for t in TEMPLATES:
		if t["id"] == m["tpl"]:
			return t
	return {}


# ------------------------------------------------------------------ text

## The mission as the player reads it, e.g. "Reach 450 m with Pancake"
static func text(m: Dictionary) -> String:
	var t := template(m)
	var s := String(t.get("text", "?"))
	var n := int(m["target"])
	# "1 RUSH", "FLY 1 times" read better in the singular (their own translation keys)
	if n == 1:
		s = s.replace("FLY {n} times", "FLY once").replace("Clear {n} RUSH", "Clear a RUSH")
	s = Loc.t(s)
	s = s.replace("{n}", _num(n))
	if String(m["thr"]) != "":
		s = s.replace("{thr}", Loc.t(_thr_name(String(m["thr"]))))
	if String(m["map"]) != "":
		s = s.replace("{map}", Loc.t(_map_name(String(m["map"]))))
	return s


## Progress as "have/target", e.g. "320/450"
static func progress_text(m: Dictionary) -> String:
	return Loc.ltr("%s/%s" % [_num(mini(int(m["have"]), int(m["target"]))), _num(int(m["target"]))])


static func _num(n: int) -> String:
	return Num.fmt(n)


static func _thr_name(id: String) -> String:
	for t in Throwables.all():
		if t["id"] == id:
			return String(t["name"])
	return id


static func _map_name(id: String) -> String:
	for t in Themes.all():
		if t["id"] == id:
			return String(t["name"])
	return id


static func gold_of(m: Dictionary) -> int:
	var g := int(GOLD.get(String(template(m).get("slot", "general")), 0))
	return g * HARD_GOLD if bool(m.get("hard", false)) else g


# ------------------------------------------------------------------ rank

func rank() -> int:
	return 1 + done_total / MISSIONS_PER_RANK


## Finished missions inside the current rank (0 .. MISSIONS_PER_RANK - 1)
func rank_step() -> int:
	return done_total % MISSIONS_PER_RANK


static func title_for(r: int) -> String:
	var name := String(TITLES[0][1])
	for t in TITLES:
		if r >= int(t[0]):
			name = String(t[1])
	return name


## e.g. "SKIPPER 9"
func rank_text() -> String:
	return "%s %d" % [title_for(rank()), rank()]


static func rank_gold(r: int) -> int:
	return mini(RANK_GOLD_MAX, RANK_GOLD_BASE + RANK_GOLD_PER * r)


# ------------------------------------------------------------------ swap

func swap_price() -> int:
	return int(SWAP_PRICES[mini(swaps_today, SWAP_PRICES.size() - 1)])


func can_swap(i: int) -> bool:
	return i >= 0 and i < list.size() and not bool(list[i]["done"])


## Replaces mission i with another of the same slot (a different template, throwable or map).
## The caller takes swap_price() gold first. Returns false when it cannot be swapped.
func swap(i: int, ctx: Dictionary) -> bool:
	if not can_swap(i):
		return false
	var old: Dictionary = list[i]
	var slot := String(template(old)["slot"])
	var avoid := []
	for j in list.size():
		if j != i:
			avoid.append(String(template(list[j])["stat"]))
	var m := _make(slot, ctx, avoid, [String(old["tpl"])], bool(old.get("hard", false)))
	# One template per slot can come back with a different throwable or map
	if String(m["tpl"]) == String(old["tpl"]) and m["thr"] == old["thr"] and m["map"] == old["map"]:
		return false
	list[i] = m
	swaps_today += 1
	_long_above_dailies()
	return true


# ------------------------------------------------------------------ runs

func start_run(map_id: String, thr_id: String) -> void:
	run_map = map_id
	run_thr = thr_id
	run_done = []


func _applies(m: Dictionary) -> bool:
	if String(m["thr"]) != "" and m["thr"] != run_thr:
		return false
	if String(m["map"]) != "" and m["map"] != run_map:
		return false
	return true


## How far the run in progress has brought mission m (not kept until end_run)
func _value(m: Dictionary, stats: Dictionary) -> int:
	var v := int(stats.get(String(template(m)["stat"]), 0))
	if String(template(m)["scope"]) == "day":
		return int(m["have"]) + v
	return maxi(int(m["have"]), v)


## Called during a real run when its numbers change. Returns how many missions it just finished
## (the game says GOAL! once for them).
func on_stats(stats: Dictionary) -> int:
	if run_map == "":
		return 0
	var n := 0
	for i in list.size():
		var m: Dictionary = list[i]
		if bool(m["done"]) or i in run_done or not _applies(m):
			continue
		if _value(m, stats) >= int(m["target"]):
			run_done.append(i)
			n += 1
	if not long.is_empty() and not bool(long["done"]) and not (-2 in run_done):
		if int(long["have"]) + int(stats.get(String(long_template(long).get("stat", "")), 0)) >= int(long["target"]):
			run_done.append(-2)
			n += 1
	return n


## Ends a run. Real runs (keep = true) add to the missions and the history and return the payout
## lines for the game over card (scripts/gold.gd format); test runs change nothing and return none.
func end_run(stats: Dictionary, keep: bool) -> Array:
	var out := []
	if not keep or run_map == "":
		run_map = ""
		return out
	# A finished run counts as one run ("Play 3 runs with ...")
	var run_stats := stats.duplicate()
	run_stats["runs"] = 1
	for i in list.size():
		var m: Dictionary = list[i]
		if bool(m["done"]) or not _applies(m):
			continue
		m["have"] = _value(m, run_stats)
		if int(m["have"]) >= int(m["target"]):
			# Done: its gold waits for COLLECT on the missions screen
			m["done"] = true
			m["paid"] = false
			out.append({"label": "GOAL", "count": 0, "gold": 0, "text": text(m)})
	if not long.is_empty() and not bool(long["done"]):
		long["have"] = int(long["have"]) + int(stats.get(String(long_template(long).get("stat", "")), 0))
		if int(long["have"]) >= int(long["target"]):
			long["done"] = true
			out.append({"label": "GOAL", "count": 0, "gold": 0, "text": long_text(long)})
	var h := {}
	for k in STATS:
		h[k] = int(stats.get(k, 0))
	history.append(h)
	while history.size() > HISTORY:
		history.pop_front()
	run_map = ""
	run_done = []
	return out


# ------------------------------------------------------------------ DIAMOND mission

## A new day: count down to the next DIAMOND mission, or bring it
func _long_day(ctx: Dictionary) -> void:
	if not long.is_empty():
		# Yesterday's DIAMOND mission ends with the day: its diamonds if finished, then a few days off
		if can_collect_long():
			auto_dia += LONG_DIAMONDS
		long = {}
		long_wait = rng.randi_range(int(LONG_GAP[0]), int(LONG_GAP[1]))
		if long_wait > 0:
			return
	elif long_wait > 0:
		long_wait -= 1
		return
	if history.size() < MIN_HISTORY:
		return
	var met: Dictionary = ctx.get("met", {})
	var pool := []
	for t in LONG_TEMPLATES:
		var need := String(t.get("needs", ""))
		if need == "seen" and not _seen(String(t["stat"])):
			continue
		if need != "" and need != "seen" and not bool(met.get(need, false)):
			continue
		if String(t["id"]) == long_last and LONG_TEMPLATES.size() > 1:
			continue
		pool.append(t)
	if pool.is_empty():
		return
	var t: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	long = {"tpl": t["id"], "target": long_target(t), "have": 0, "done": false, "paid": false}
	long_last = String(t["id"])
	_long_above_dailies()


## The DIAMOND mission is worth more than gold, so it always asks clearly more than any daily
## mission of the same kind that day (also after a SWAP brings a bigger one)
func _long_above_dailies() -> void:
	if long.is_empty() or bool(long["done"]):
		return
	var t := long_template(long)
	var top := 0
	for m in list:
		if String(template(m).get("stat", "")) == String(t["stat"]):
			top = maxi(top, int(m["target"]))
	var need := int(ceil(top * LONG_OVER / float(t["step"]))) * int(t["step"])
	if need > int(long["target"]):
		long["target"] = need


## About LONG_RUNS of the player's average runs (a day's play)
func long_target(t: Dictionary) -> int:
	var sum := 0.0
	for h in history:
		sum += float(h.get(String(t["stat"]), 0))
	var v := sum / maxf(1.0, history.size()) * LONG_RUNS
	var step := int(t["step"])
	return maxi(int(t["lo"]), int(round(v / step)) * step)


static func long_template(m: Dictionary) -> Dictionary:
	for t in LONG_TEMPLATES:
		if t["id"] == m.get("tpl", ""):
			return t
	return {}


static func long_text(m: Dictionary) -> String:
	return Loc.t(String(long_template(m).get("text", "?"))).replace("{n}", _num(int(m["target"])))


func can_collect_long() -> bool:
	return not long.is_empty() and bool(long["done"]) and not bool(long["paid"])


## Collects the DIAMOND mission: returns its diamonds (the card stays, ticked, until the day ends)
func collect_long() -> int:
	if not can_collect_long():
		return 0
	long["paid"] = true
	return LONG_DIAMONDS


# ------------------------------------------------------------------ collect

func can_collect(i: int) -> bool:
	return i >= 0 and i < list.size() and bool(list[i]["done"]) and not bool(list[i].get("paid", false))


## Collects mission i: its gold, plus the rank gold if this raises the rank.
## Returns {"gold": total, "rank_up": new rank or 0}.
func collect(i: int) -> Dictionary:
	if not can_collect(i):
		return {"gold": 0, "rank_up": 0}
	var m: Dictionary = list[i]
	m["paid"] = true
	var old_rank := rank()
	done_total += 1
	var g := gold_of(m)
	var up := 0
	for r in range(old_rank + 1, rank() + 1):
		g += rank_gold(r)
		up = r
	return {"gold": g, "rank_up": up}


## The all-3 bonus comes after the 3 missions themselves are collected: offered next to a mission
## still waiting, its COLLECT read as "collect all" (players thought it paid the other missions again)
func can_collect_bonus() -> bool:
	if ALL_DONE_BONUS <= 0 or not all_done() or all_paid:
		return false
	for m in list:
		if not bool(m.get("paid", false)):
			return false
	return true


func collect_bonus() -> int:
	if not can_collect_bonus():
		return 0
	all_paid = true
	return ALL_DONE_BONUS


## Rewards waiting for COLLECT (missions and the all-3 bonus)
func to_collect() -> int:
	var n := 0
	for i in list.size():
		if can_collect(i):
			n += 1
	return n + (1 if can_collect_bonus() else 0) + (1 if can_collect_long() else 0)


func all_done() -> bool:
	if list.size() < SLOTS.size():
		return false
	for m in list:
		if not bool(m["done"]):
			return false
	return true


# ------------------------------------------------------------------ auto-open rule

## The missions screen opens by itself on the first visit to the menu each day, until the player
## closes it once that day.
func should_auto_open(date: String) -> bool:
	return auto_opened < date


func mark_auto_opened(date: String) -> void:
	auto_opened = date


# ------------------------------------------------------------------ save

func load_from(cf: ConfigFile) -> void:
	day = String(cf.get_value(SECTION, "day", ""))
	list = cf.get_value(SECTION, "list", [])
	prev_ids = cf.get_value(SECTION, "prev_ids", [])
	swaps_today = int(cf.get_value(SECTION, "swaps_today", 0))
	done_total = int(cf.get_value(SECTION, "done_total", 0))
	history = cf.get_value(SECTION, "history", [])
	auto_opened = String(cf.get_value(SECTION, "auto_opened", ""))
	salt = int(cf.get_value(SECTION, "salt", 0))
	all_paid = bool(cf.get_value(SECTION, "all_paid", false))
	long = cf.get_value(SECTION, "long", {})
	long_wait = int(cf.get_value(SECTION, "long_wait", 0))
	long_last = String(cf.get_value(SECTION, "long_last", ""))
	if not long.is_empty() and long_template(long).is_empty():
		long = {}
	# A save from an older build, or a template removed since: start the day again
	for m in list:
		if template(m).is_empty():
			list = []
			day = ""
			break


func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "day", day)
	cf.set_value(SECTION, "list", list)
	cf.set_value(SECTION, "prev_ids", prev_ids)
	cf.set_value(SECTION, "swaps_today", swaps_today)
	cf.set_value(SECTION, "done_total", done_total)
	cf.set_value(SECTION, "history", history)
	cf.set_value(SECTION, "auto_opened", auto_opened)
	cf.set_value(SECTION, "salt", salt)
	cf.set_value(SECTION, "all_paid", all_paid)
	cf.set_value(SECTION, "long", long)
	cf.set_value(SECTION, "long_wait", long_wait)
	cf.set_value(SECTION, "long_last", long_last)
