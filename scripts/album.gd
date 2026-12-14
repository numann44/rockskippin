extends RefCounted
## The creature album: which creature a LONG or QUICK obstacle wears, and what the player has found.
##
## Purely presentational. The event director alone decides WHEN a LONG or QUICK break comes and how
## hard it is; this only picks WHICH creature of the map shows up for it, with its own random stream
## (rng), so the game plays exactly the same whatever creature appears (tests/album_check.gd).
##
## Discovery (user, 2026-12-12: some runs bring 2-3 new ones, spread through the run and down to
## chance; Epic and Legendary may come before the Commons are done, but stay truly rare). Most
## obstacles wear a creature the player has already found on that map (FAMILIAR weights). New ones
## come through a few "new slots" per run:
## - The first run on a map has NEW_FIRST slots, all Common, one LONG and one QUICK.
## - Every later run rolls its slot count from NEW_SLOTS (0, 1, 2 or 3). After DRY_RUNS runs on the
##   map without a find, a run rolled 0 gets 1.
## - A slot fills the next obstacle from SLOT_START on, and new ones stay SLOT_GAP obstacles apart,
##   so they spread through the run and never come back to back.
## - Each slot rolls its tier by how far the run is: tier_odds() grows from ODDS_BASE to
##   ODDS_BASE + ODDS_TOP as the score nears ODDS_FULL (soft curve, ODDS_CURVE), so long runs are
##   where rare things live but any run can get lucky. Epic odds shrink as the map's Epics are found
##   (EPIC_LEFT). Runs on the map since that tier's last find add a slow pity (PITY_GROW, PITY_POW,
##   up to PITY_CAP x). At most one Rare/Epic/Legendary per run. Nothing depends on how full the
##   album is. A slot whose tier has nobody left for that kind stays open for a later obstacle.
## Tuned with an album simulation on the game's own score data (_generator/albumsim13_depth.py,
## median runs on one map): an average player finds its Commons in ~35 runs, a first Epic in ~30,
## a first Legendary in ~100 and the whole map in ~245 (10% have a Legendary within 50 runs); a
## strong one ~25 / ~26 / ~70 / ~195; a beginner the whole map in ~380.
## Variety (user, 2026-12-11: the same creature kept coming back in one run): the creatures already
## found are dealt from a shuffled deck per kind, so none comes twice before the deck is used up;
## ones not shown for a few runs lean to the front, and a creature found in this run is left out
## of the deck for the rest of it while there is anyone else. One kind (LONG or QUICK) with nothing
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
const Themes := preload("res://scripts/themes.gd")

const TIERS := ["common", "rare", "epic", "legendary"]
## New slots: the first run on a map, then the odds of 0, 1, 2 or 3 in a later run
const NEW_FIRST := 2
const NEW_SLOTS := [0.40, 0.40, 0.15, 0.05]
## Runs on a map without a find before a run is sure to get one slot
const DRY_RUNS := 4
## First obstacle of a run (per map) a slot may fill, and obstacles between two new ones
const SLOT_START := 1
const SLOT_GAP := 2
## Odds per slot for each rarer tier: ODDS_BASE + ODDS_TOP x (score / ODDS_FULL)^ODDS_CURVE
const ODDS_BASE := {"rare": 0.025, "epic": 0.022, "legendary": 0.0003}
const ODDS_TOP := {"rare": 0.10, "epic": 0.010, "legendary": 0.0007}
const ODDS_FULL := {"rare": 1500.0, "epic": 2500.0, "legendary": 4000.0}
const ODDS_CURVE := 1.5
## Epic odds x (share of the map's Epics still missing)^EPIC_LEFT
const EPIC_LEFT := 1.4
## Pity per run on the map since that tier's last find: x (1 + GROW x runs^POW), at most CAP
const PITY_GROW := {"rare": 0.03, "epic": 0.015, "legendary": 0.0015}
const PITY_POW := {"rare": 1.0, "epic": 1.0, "legendary": 2.0}
const PITY_CAP := {"rare": 2.0, "epic": 2.0, "legendary": 25.0}
## Runs per map the usual score is taken from
const RECENT_RUNS := 10
## How much a creature not shown for a while leans to the front of the deck (per run, up to 6)
const STALE_LEAN := 0.5
## How often each found creature comes back, by tier
const FAMILIAR := {"common": 1.0, "rare": 0.5, "epic": 0.25, "legendary": 0.1}
## Gold for each creature found, by tier (paid at game over), and for completing a map's whole
## album (2026-12-12: not paid at game over, the player collects it on that map's album page)
const GOLD := {"common": 5, "rare": 15, "epic": 40, "legendary": 100}
## Gold for finding every creature of one rarity on a map (user, 2026-12-14: a reward per rarity,
## rising with rarity, collected on the album page).
const TIER_GOLD := {"common": 250, "rare": 500, "epic": 750, "legendary": 1000}
## Diamonds with a rarity's reward (user, 2026-12-14: none; only the whole map pays diamonds)
const TIER_DIAMONDS := {"common": 0, "rare": 0, "epic": 0, "legendary": 0}
## The whole map's album complete: its own reward, gold and diamonds, collected at the top of the page
const MAP_GOLD := 1500
const MAP_DIAMONDS := 20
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
## This run: ids found, sets completed, the last pick per kind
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
	budget.clear()
	run_found.clear()
	run_sets.clear()
	last.clear()


func _budget(map_id: String) -> Dictionary:
	if not budget.has(map_id):
		var fresh_map := found_count(map_id) == 0
		for t in ["new", "rare", "epic", "legendary"]:
			var key: String = map_id + ":" + t
			pity[key] = int(pity.get(key, 0)) + 1
		var slots := NEW_FIRST
		if not fresh_map:
			slots = 0
			var x := rng.randf()
			var acc := 0.0
			for n in NEW_SLOTS.size():
				acc += float(NEW_SLOTS[n])
				if x < acc:
					slots = n
					break
			if slots == 0 and int(pity[map_id + ":new"]) - 1 >= DRY_RUNS:
				slots = 1
		budget[map_id] = {"slots": slots, "special": not fresh_map, "n": 0, "last_new": -99,
			# The first run on a map shares its finds between LONG and QUICK
			"per_kind": {"long": NEW_FIRST / 2, "quick": NEW_FIRST - NEW_FIRST / 2} if fresh_map else {}}
	return budget[map_id]


## Odds that a new slot at this score is of a rarer tier (see the top of the file)
func tier_odds(map_id: String, tier: String, score: int) -> float:
	var x := pow(clampf(float(score) / float(ODDS_FULL[tier]), 0.0, 1.0), ODDS_CURVE)
	var odds: float = float(ODDS_BASE[tier]) + float(ODDS_TOP[tier]) * x
	var runs: int = maxi(int(pity.get(map_id + ":" + tier, 1)) - 1, 0)
	odds *= minf(1.0 + float(PITY_GROW[tier]) * pow(float(runs), float(PITY_POW[tier])), float(PITY_CAP[tier]))
	if tier == "epic":
		var all := of_map(map_id, "", "epic").size()
		var left := 0
		for e in of_map(map_id, "", "epic"):
			if not seen.has(String(e["id"])):
				left += 1
		if all > 0:
			odds *= pow(float(left) / float(all), EPIC_LEFT)
	return odds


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
	var idx: int = int(b["n"])
	b["n"] = idx + 1
	var kind_left: bool = int((b["per_kind"] as Dictionary).get(kind, 1)) > 0
	var slot_open: bool = int(b["slots"]) > 0 and kind_left and idx >= SLOT_START and idx - int(b["last_new"]) >= SLOT_GAP
	if slot_open or fam.is_empty():
		var tier := "common"
		if bool(b["special"]) and not fam.is_empty():
			var x := rng.randf()
			var acc := 0.0
			for t in ["legendary", "epic", "rare"]:
				acc += tier_odds(map_id, t, score)
				if x < acc:
					tier = t
					break
		var fresh := _with_art(map_id, kind, tier, false)
		if fresh.is_empty() and fam.is_empty():
			fresh = _with_art(map_id, kind, "common", false)
		if not fresh.is_empty():
			id = fresh[rng.randi_range(0, fresh.size() - 1)]
			b["slots"] = maxi(int(b["slots"]) - 1, 0)
			b["last_new"] = idx
			if tier != "common":
				b["special"] = false
			if (b["per_kind"] as Dictionary).has(kind):
				b["per_kind"][kind] = int(b["per_kind"][kind]) - 1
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
		pity[map_id + ":new"] = 0
		var tier := String(entry(id)["tier"])
		if tier != "common":
			pity[map_id + ":" + tier] = 0
		if not sets_done.has(map_id) and found_count(map_id) >= of_map(map_id).size():
			sets_done[map_id] = true
			run_sets.append(map_id)
	return is_new


## This run's album lines for the game over card: {"label", "count", "gold", "icons", "no_gold"}.
## Finds pay there by tier; rarity rewards wait on the album page (collect_tier).
func reward_lines() -> Array:
	var out := []
	if not run_found.is_empty():
		var g := 0
		for id in run_found:
			g += int(GOLD[entry(id)["tier"]])
		out.append({"label": "NEW", "count": run_found.size(), "gold": g, "icons": run_found.duplicate()})
	for m in run_sets:
		out.append({"label": "SET COMPLETE", "count": 0, "gold": 0, "no_gold": true})
	return out


## Maps whose whole-album reward was collected (before 2026-12-14 the old 2000 gold, which also
## counts every rarity reward of that map as paid)
var sets_paid := {}
## Rarity rewards collected: "map:tier" -> true
var tiers_paid := {}


## Found / all creatures of one rarity on a map
func tier_progress(map_id: String, tier: String) -> Vector2i:
	var all := of_map(map_id, "", tier)
	var n := 0
	for e in all:
		if seen.has(String(e["id"])):
			n += 1
	return Vector2i(n, all.size())


## Every creature of that rarity is found and its gold not collected yet
func can_collect_tier(map_id: String, tier: String) -> bool:
	if tiers_paid.has(map_id + ":" + tier) or sets_paid.has(map_id):
		return false
	var p := tier_progress(map_id, tier)
	return p.y > 0 and p.x >= p.y


func tier_paid(map_id: String, tier: String) -> bool:
	return tiers_paid.has(map_id + ":" + tier) or sets_paid.has(map_id)


## Any album reward waiting on any map (the menu's album mark)
func set_waiting() -> bool:
	for t in Themes.all():
		if can_collect_map(String(t["id"])):
			return true
		for tier in TIERS:
			if can_collect_tier(String(t["id"]), tier):
				return true
	return false


## Takes a rarity's reward once: {"gold", "diamonds"}
func collect_tier(map_id: String, tier: String) -> Dictionary:
	if not can_collect_tier(map_id, tier):
		return {"gold": 0, "diamonds": 0}
	tiers_paid[map_id + ":" + tier] = true
	return {"gold": int(TIER_GOLD[tier]), "diamonds": int(TIER_DIAMONDS[tier])}


## The whole map's album is found and its own reward not collected yet
func can_collect_map(map_id: String) -> bool:
	return sets_done.has(map_id) and not sets_paid.has(map_id)


## Takes the whole map's reward once: {"gold", "diamonds"}
func collect_map(map_id: String) -> Dictionary:
	if not can_collect_map(map_id):
		return {"gold": 0, "diamonds": 0}
	sets_paid[map_id] = true
	return {"gold": MAP_GOLD, "diamonds": MAP_DIAMONDS}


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
	sets_paid = {}
	for m in cf.get_value("album", "sets_paid", []):
		sets_paid[String(m)] = true
	tiers_paid = {}
	for k in cf.get_value("album", "tiers_paid", []):
		tiers_paid[String(k)] = true


func save_to(cf: ConfigFile) -> void:
	cf.set_value("album", "fresh", fresh)
	cf.set_value("album", "seen", seen)
	cf.set_value("album", "first", first)
	cf.set_value("album", "pity", pity)
	cf.set_value("album", "recent", recent)
	cf.set_value("album", "run_no", run_no)
	cf.set_value("album", "shown_at", shown_at)
	cf.set_value("album", "sets", sets_done.keys())
	cf.set_value("album", "sets_paid", sets_paid.keys())
	cf.set_value("album", "tiers_paid", tiers_paid.keys())
