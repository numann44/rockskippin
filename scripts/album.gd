extends RefCounted
## The creature album: which creature a LONG or QUICK obstacle wears, and what the player has found.
##
## Purely presentational. The event director alone decides WHEN a LONG or QUICK break comes and how
## hard it is; this only picks WHICH creature of the map shows up for it, with its own random stream
## (rng), so the game plays exactly the same whatever creature appears (tests/album_check.gd).
##
## Discovery is slow on purpose (user, 2026-12-07: ten NEW in one run was far too fast). Most
## obstacles wear a creature the player has already found on that map (FAMILIAR weights). A new
## one only comes through a small per-run allowance (user, 2026-12-07: the first run brings 2-3,
## then creatures already met come back more and new ones trickle in after some runs; Rare with low
## odds, Epic and Legendary very, very rare and only after some distance, odds growing slowly the
## more the map is played):
## - Common: NEW_COMMON_FIRST in the first run on a map (half LONG, half QUICK). After that a run gets one new Common with
##   odds COMMON_RUN (lower the more Commons are found, never under COMMON_RUN_MIN), growing by
##   COMMON_GROW x for every run since the last new Common, and for sure once COMMON_GAP runs (+1
##   per 5 Commons found) have passed without one. Each obstacle rolls COMMON_CHANCE while the
##   allowance lasts. A run that goes far earns one more (user, 2026-12-11): past BONUS_USUAL x the
##   player's usual score on that map (median of the last runs there, at least BONUS_MIN) or past
##   the shared BEST, at most one extra a run.
## - Rare, Epic, Legendary: at most one per run. Each tier is rolled ONCE per run, when the score
##   passes the point where it opens (TIER_OPEN, rolled per run) and the map already has GATE[tier]
##   creatures found. Odds start at SPECIAL[tier] and grow by GROW[tier] x SPECIAL for every run
##   played on the map since that tier's last find (saved in pity), up to CAP[tier].
## Variety (user, 2026-12-11: the same creature kept coming back in one run): the creatures already
## found are dealt from a shuffled deck per kind, so none comes twice before the deck is used up;
## ones not shown for a few runs lean to the front, and a creature found in this run is left out
## of the deck for the rest of it while there is anyone else.
## Tuned with an album simulation on the game's own score data (_generator/albumsim5_variety.py,
## median runs on one map): an average player finds its commons in ~34 runs, a first Legendary in
## ~110 and the whole map in ~290; a strong one ~38 / ~70 / ~180. A
## beginner who never passes ~700 does not meet a Legendary. One kind (LONG or QUICK) with nothing
## found yet always gets a new Common, so the album never starts empty.
##
## Found: a creature counts once the stone has passed over or under it and landed the skip after
## (main.gd calls passed()). Every pass adds to its SEEN count on the card.
##
## A creature whose art (<id>.png) is not in the game yet never shows up and stays locked in the
## album, so new art folders fill the album in as they arrive.

const Roster := preload("res://scripts/album_roster.gd")
const Art := preload("res://scripts/art.gd")
const Sizes := preload("res://scripts/album_sizes.gd")

const TIERS := ["common", "rare", "epic", "legendary"]
## Score range in a run where each rarer tier gets its one discovery roll (rolled once per run)
const TIER_OPEN := {"common": [0, 0], "rare": [100, 250], "epic": [350, 600], "legendary": [700, 1000]}
## Creatures already found on the map before a tier can be discovered (commons come first)
const GATE := {"rare": 6, "epic": 12, "legendary": 16}
## Starting odds of the one roll per run for each rarer tier, what each run on the map without a
## find of that tier adds (x starting odds), and the most the odds can reach
const SPECIAL := {"rare": 0.10, "epic": 0.012, "legendary": 0.004}
const GROW := {"rare": 0.05, "epic": 0.06, "legendary": 0.06}
const CAP := {"rare": 0.4, "epic": 0.15, "legendary": 0.1}
## New Commons per run (the first run on a map, then later runs), and per obstacle while that
## allowance lasts
const NEW_COMMON := 1
const NEW_COMMON_FIRST := 4
## A run that goes far: one more new Common past this x the usual score on the map (or past BEST)
const BONUS_USUAL := 1.5
const BONUS_MIN := 250.0
## Runs per map the usual score is taken from
const RECENT_RUNS := 10
## How much a creature not shown for a while leans to the front of the deck (per run, up to 6)
const STALE_LEAN := 0.5
const COMMON_CHANCE := 0.85
## Odds that a later run gets its new Common (see the top of the file)
const COMMON_RUN := 0.5
const COMMON_RUN_DROP := 0.02
const COMMON_RUN_MIN := 0.12
const COMMON_GROW := 0.4
const COMMON_GAP := 3
## How often each found creature comes back, by tier
const FAMILIAR := {"common": 1.0, "rare": 0.5, "epic": 0.25, "legendary": 0.1}
## Gold for each creature found, by tier, and for completing a map's whole set
const GOLD := {"common": 5, "rare": 15, "epic": 40, "legendary": 100}
const SET_GOLD := 300
## Rarity colors (cards, the NEW! word)
const COLOR := {"common": Color("#8fc77a"), "rare": Color("#6fb7e0"), "epic": Color("#a98be0"), "legendary": Color("#ffd166")}
const QUICK_SCALE := {"common": 0.8, "rare": 0.82, "epic": 0.86, "legendary": 0.95}
## New QUICK creatures are drawn at different sizes on their canvas, so each is scaled to a drawn
## size by rarity (the larger of its width and 1.4x its height, in world units). The older ones sit
## around 260-300; rarer ones are a little bigger so they stand out. Presentation only: the lowest
## point always sits QUICK_GAP above the water.
const QUICK_SIZE := {"common": 275.0, "rare": 295.0, "epic": 325.0, "legendary": 360.0}
## Extra size for QUICK creatures the rule above shrinks: thin or wide ones (a snake, an
## albatross with spread wings), groups with gaps (three birds, krill) and very small drawings.
## About their covered area against the others'. Presentation only, like QUICK_SIZE.
const QUICK_BOOST := {
	"obs_sunset_albatross": 1.35, "obs_flying_snake": 1.45, "obs_sprinkle_birds": 1.45,
	"obs_krill_cloud": 1.35, "obs_foil_bird": 1.3, "obs_cinder_hummingbird": 1.3,
}

var rng := RandomNumberGenerator.new()
## id -> times passed
var seen := {}
## id -> score in the run it was first found
var first := {}
## Maps whose whole set is found (set bonus paid)
var sets_done := {}
## This run: where each tier opens, ids found, sets completed, the last pick per kind
var opens := {}
## The shared BEST when this run started, and this run's decks (map:kind -> ids left)
var run_best := 0
var decks := {}
## Saved: last scores per map (usual distance), runs played, and the run each creature last showed
var recent := {}
var run_no := 0
var shown_at := {}
## map + tier -> runs played on the map since that tier's last find there (saved)
var pity := {}
## This run, per map: {"common": new Commons left, "special": rarer finds left, "rolled": {tier: true}}
var budget := {}
var run_found: Array = []
var run_sets: Array = []
var last := {}

static var _by_id := {}
static var _art := {}


static func entry(id: String) -> Dictionary:
	if _by_id.is_empty():
		for e in Roster.ALL:
			_by_id[String(e["id"])] = e
	return _by_id.get(id, {})


## Every creature of a map, optionally one kind and/or one tier, in roster order
static func of_map(map_id: String, kind := "", tier := "") -> Array:
	var out := []
	for e in Roster.ALL:
		if e["map"] == map_id and (kind == "" or e["kind"] == kind) and (tier == "" or e["tier"] == tier):
			out.append(e)
	return out


static var _scale := {}


## True once the creature's art is in the game
static func has_art(id: String) -> bool:
	if not _art.has(id):
		# Only looks the file up: loading every creature of a map here froze the first event of a run
		_art[id] = Art.has(id)
	return _art[id]


## The obstacle settings (scripts/obstacles.gd format) for a roster creature
static func obstacle_cfg(id: String) -> Dictionary:
	var e := entry(id)
	if e.is_empty():
		return {}
	if e["kind"] == "long":
		return {"kind": "long", "fallback": ""}
	return {"kind": "quick", "scale": quick_scale(id), "hang": false}


## Scale that brings a QUICK creature's drawn part to its rarity's size (cached per id)
static func quick_scale(id: String) -> float:
	if _scale.has(id):
		return _scale[id]
	var tier := String(entry(id)["tier"])
	var sc: float = QUICK_SCALE[tier]
	# The drawn size comes from a table made ahead (tools/gen_album_sizes.gd): reading the picture
	# back from the GPU here stalled the frame a QUICK creature first appeared in
	var used := Vector2i.ZERO
	if Sizes.USED.has(id):
		used = Sizes.USED[id]
	else:
		var tex := Art.tex(id)
		var img := tex.get_image() if tex else null
		if img:
			if img.is_compressed():
				img.decompress()
			used = img.get_used_rect().size
	if used != Vector2i.ZERO:
		var drawn := maxf(float(used.x), float(used.y) * 1.4)
		if drawn > 8.0:
			sc = clampf(float(QUICK_SIZE[tier]) / drawn, 0.6, 1.5)
	sc = minf(sc * float(QUICK_BOOST.get(id, 1.0)), 1.6)
	_scale[id] = sc
	return sc


func is_found(id: String) -> bool:
	return seen.has(id)


func found_count(map_id: String) -> int:
	var n := 0
	for e in of_map(map_id):
		if seen.has(String(e["id"])):
			n += 1
	return n


func start_run(best := 0) -> void:
	run_best = best
	run_no += 1
	decks.clear()
	opens.clear()
	for t in TIERS:
		var r: Array = TIER_OPEN[t]
		opens[t] = rng.randf_range(float(r[0]), float(r[1]))
	budget.clear()
	run_found.clear()
	run_sets.clear()
	last.clear()


func _budget(map_id: String) -> Dictionary:
	if not budget.has(map_id):
		var fresh_map := found_count(map_id) == 0
		budget[map_id] = {"common": NEW_COMMON_FIRST if fresh_map else _common_roll(map_id),
			"special": 0 if fresh_map else 1, "rolled": {}, "bonus": false,
			# The first run on a map shares its finds between LONG and QUICK
			"per_kind": {"long": NEW_COMMON_FIRST / 2, "quick": NEW_COMMON_FIRST - NEW_COMMON_FIRST / 2} if fresh_map else {}}
		for t in ["rare", "epic", "legendary"]:
			var key: String = map_id + ":" + t
			pity[key] = int(pity.get(key, 0)) + 1
	return budget[map_id]


## 0 or NEW_COMMON: whether this run (not the first on the map) may bring a new Common
func _common_roll(map_id: String) -> int:
	var key: String = map_id + ":common"
	var runs: int = int(pity.get(key, 0)) + 1
	pity[key] = runs
	var have := 0
	for e in of_map(map_id, "", "common"):
		if seen.has(String(e["id"])):
			have += 1
	var odds: float = maxf(COMMON_RUN - COMMON_RUN_DROP * have, COMMON_RUN_MIN) * (1.0 + COMMON_GROW * (runs - 1))
	if runs >= COMMON_GAP + floori(have / 5.0):
		odds = 1.0
	return NEW_COMMON if rng.randf() < odds else 0


## The player's usual score on a map: the median of its last runs (0 until there are 3)
func usual(map_id: String) -> float:
	var a: Array = (recent.get(map_id, []) as Array).duplicate()
	if a.size() < 3:
		return 0.0
	a.sort()
	return float(a[a.size() / 2])


## A run ended on a map (real runs only): remembered for the usual score
func end_run(map_id: String, score: int) -> void:
	var a: Array = recent.get(map_id, [])
	a.append(score)
	while a.size() > RECENT_RUNS:
		a.pop_front()
	recent[map_id] = a


## One more new Common once a run goes far (at most once a run)
func _maybe_bonus(map_id: String, b: Dictionary, score: int) -> void:
	if bool(b["bonus"]) or found_count(map_id) == 0:
		return
	var u := usual(map_id)
	var far := u > 0.0 and float(score) >= maxf(u * BONUS_USUAL, BONUS_MIN)
	var record := run_best > 0 and score > run_best
	if far or record:
		b["bonus"] = true
		b["common"] = int(b["common"]) + 1


## The next found creature from this run's shuffled deck for a kind
func _deal(map_id: String, kind: String, fam: Array, fam_w: Array) -> String:
	var key := map_id + ":" + kind
	var deck: Array = decks.get(key, [])
	# Leave out what was found in this run while anyone else is there
	var pool := []
	var w := []
	for i in fam.size():
		if not run_found.has(fam[i]):
			pool.append(fam[i])
			w.append(fam_w[i])
	if pool.is_empty():
		pool = fam.duplicate()
		w = fam_w.duplicate()
	deck = deck.filter(func(x): return pool.has(x))
	if deck.is_empty():
		# Weighted shuffle: tier weight, leaning to ones not shown for a few runs
		var keyed := []
		for i in pool.size():
			var since: int = mini(run_no - int(shown_at.get(pool[i], run_no - 6)), 6)
			var wt: float = float(w[i]) * (1.0 + STALE_LEAN * float(maxi(since, 0)))
			keyed.append([-pow(rng.randf(), 1.0 / maxf(wt, 0.001)), pool[i]])
		keyed.sort_custom(func(x, y): return x[0] < y[0])
		for k in keyed:
			deck.append(k[1])
		if deck.size() > 1 and deck[0] == last.get(kind, ""):
			deck.append(deck.pop_front())
	var id: String = deck.pop_front()
	decks[key] = deck
	return id


func _with_art(map_id: String, kind: String, tier: String, found: bool) -> Array:
	var out := []
	for e in of_map(map_id, kind, tier):
		var id := String(e["id"])
		if has_art(id) and seen.has(id) == found:
			out.append(id)
	return out


## The creature a new LONG or QUICK obstacle wears, or "" when the map has none with art yet
## (the caller then uses its older obstacle list).
func pick(map_id: String, kind: String, score: int) -> String:
	var b := _budget(map_id)
	var fam := []
	var fam_w := []
	for t in TIERS:
		for id in _with_art(map_id, kind, t, true):
			fam.append(id)
			fam_w.append(float(FAMILIAR[t]))
	var id := ""
	_maybe_bonus(map_id, b, score)
	# One discovery roll per rarer tier per run, rarest first
	if int(b["special"]) > 0:
		var have := found_count(map_id)
		for t in ["legendary", "epic", "rare"]:
			if b["rolled"].has(t) or float(score) < float(opens[t]) or have < int(GATE[t]):
				continue
			var fresh := _with_art(map_id, kind, t, false)
			if fresh.is_empty():
				continue
			b["rolled"][t] = true
			var key: String = map_id + ":" + t
			var runs_since: int = maxi(int(pity.get(key, 1)) - 1, 0)
			var odds: float = minf(float(SPECIAL[t]) * (1.0 + float(GROW[t]) * runs_since), float(CAP[t]))
			if rng.randf() < odds:
				id = fresh[rng.randi_range(0, fresh.size() - 1)]
				b["special"] = int(b["special"]) - 1
				pity[key] = 0
				break
	# A new Common now and then
	var kind_left: bool = int((b["per_kind"] as Dictionary).get(kind, 1)) > 0
	if id == "" and (int(b["common"]) > 0 and kind_left and rng.randf() < COMMON_CHANCE or fam.is_empty()):
		var fresh := _with_art(map_id, kind, "common", false)
		if not fresh.is_empty():
			id = fresh[rng.randi_range(0, fresh.size() - 1)]
			b["common"] = int(b["common"]) - 1
			if (b["per_kind"] as Dictionary).has(kind):
				b["per_kind"][kind] = int(b["per_kind"][kind]) - 1
			pity[map_id + ":common"] = 0
	# Otherwise someone already found, dealt from the run's shuffled deck
	if id == "" and not fam.is_empty():
		id = _deal(map_id, kind, fam, fam_w)
	if id == "":
		# Nothing found and no new Common left for this kind: any creature with art
		for t in TIERS:
			var any := _with_art(map_id, kind, t, false)
			if not any.is_empty():
				id = any[0]
				break
	if id == "":
		return ""
	last[kind] = id
	shown_at[id] = run_no
	return id


## The stone passed this creature and landed: count it. Returns true when it is a new find.
func passed(id: String, score: int) -> bool:
	if entry(id).is_empty():
		return false
	var is_new := not seen.has(id)
	seen[id] = int(seen.get(id, 0)) + 1
	if is_new:
		fresh[id] = _fresh_stamp()
		first[id] = score
		run_found.append(id)
		var map_id := String(entry(id)["map"])
		if not sets_done.has(map_id) and found_count(map_id) >= of_map(map_id).size():
			sets_done[map_id] = true
			run_sets.append(map_id)
	return is_new


## This run's album gold, as game over lines: {"label", "count", "gold", "icons"}
func reward_lines() -> Array:
	var out := []
	if not run_found.is_empty():
		var g := 0
		for id in run_found:
			g += int(GOLD[entry(id)["tier"]])
		out.append({"label": "NEW", "count": run_found.size(), "gold": g, "icons": run_found.duplicate()})
	for m in run_sets:
		out.append({"label": "SET COMPLETE", "count": 0, "gold": SET_GOLD})
	return out


## Creatures found but not looked at in the album yet (id -> order of the find), over any number of runs. Their
## cards are marked NEW and the album opens on them; one stops being NEW when the player leaves its
## map's page in the album (seen_page). The menu's album button shows a mark while any is left.
var fresh := {}


func _fresh_stamp() -> int:
	var top := 0
	for v in fresh.values():
		top = maxi(top, int(v))
	return top + 1


## The map of the most recent NEW find, or "" when nothing is NEW
func latest_fresh_map() -> String:
	var best := -1
	var out := ""
	for id in fresh:
		if int(fresh[id]) > best:
			best = int(fresh[id])
			out = String(entry(id).get("map", ""))
	return out


## True while some found creature has not been looked at in the album
func has_fresh() -> bool:
	return not fresh.is_empty()


func is_fresh(id: String) -> bool:
	return fresh.has(id)


## Ids still NEW on a map, in roster order
func fresh_on(map_id: String) -> Array:
	var out := []
	for e in of_map(map_id):
		if fresh.has(String(e["id"])):
			out.append(String(e["id"]))
	return out


## The player looked at a map's page: its creatures are not NEW any more. True if any changed.
func seen_page(map_id: String) -> bool:
	var ids := fresh_on(map_id)
	for id in ids:
		fresh.erase(id)
	return not ids.is_empty()


## The player opened this creature's big card: it is not NEW any more. True if it was.
func seen_one(id: String) -> bool:
	return fresh.erase(id)


func load_from(cf: ConfigFile) -> void:
	fresh = cf.get_value("album", "fresh", {})
	seen = cf.get_value("album", "seen", {})
	first = cf.get_value("album", "first", {})
	pity = cf.get_value("album", "pity", {})
	recent = cf.get_value("album", "recent", {})
	run_no = int(cf.get_value("album", "run_no", 0))
	shown_at = cf.get_value("album", "shown_at", {})
	sets_done = {}
	for m in cf.get_value("album", "sets", []):
		sets_done[String(m)] = true


func save_to(cf: ConfigFile) -> void:
	cf.set_value("album", "fresh", fresh)
	cf.set_value("album", "seen", seen)
	cf.set_value("album", "first", first)
	cf.set_value("album", "pity", pity)
	cf.set_value("album", "recent", recent)
	cf.set_value("album", "run_no", run_no)
	cf.set_value("album", "shown_at", shown_at)
	cf.set_value("album", "sets", sets_done.keys())
