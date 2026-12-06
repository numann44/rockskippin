extends RefCounted
## The creature album: which creature a LONG or QUICK obstacle wears, and what the player has found.
##
## Purely presentational. The event director alone decides WHEN a LONG or QUICK break comes and how
## hard it is; this only picks WHICH creature of the map shows up for it, with its own random stream
## (rng), so the game plays exactly the same whatever creature appears (tests/album_check.gd).
##
## Rarity: every map has Common, Rare, Epic and Legendary creatures (scripts/album_roster.gd). At
## the start of each run every rarer tier gets a hidden score where it opens, rolled inside its
## range (TIER_OPEN), so rare creatures arrive a bit unpredictably. Once open, a tier comes with its
## weight; an Epic or Legendary still missing for this kind grows a little more likely with every
## obstacle that is not one (PITY) and is back to normal once found. Inside a tier, a creature not
## found yet comes first most of the time (PREFER_NEW). Tuned with an album simulation on the
## game's own score data: an average player finds a map's commons in ~11 runs, its first
## Legendary in ~37 and the whole map in ~120; a strong player clears a map in ~12.
##
## Found: a creature counts once the stone has passed over or under it and landed the skip after
## (main.gd calls passed()). Every pass adds to its SEEN count on the card.
##
## A creature whose art (<id>.png) is not in the game yet never shows up and stays locked in the
## album, so new art folders fill the album in as they arrive.

const Roster := preload("res://scripts/album_roster.gd")
const Art := preload("res://scripts/art.gd")

const TIERS := ["common", "rare", "epic", "legendary"]
## Score range in a run where each tier opens (rolled once per run)
const TIER_OPEN := {"common": [0, 0], "rare": [150, 350], "epic": [400, 800], "legendary": [800, 1300]}
## How likely each open tier is, against each other
const WEIGHT := {"common": 1.0, "rare": 0.6, "epic": 0.3, "legendary": 0.1}
## Weight once every creature of that tier and kind on the map is found
const WEIGHT_FOUND := {"epic": 0.15, "legendary": 0.03}
## Added to a missing Epic / Legendary's weight per obstacle without one (per map and kind)
const PITY := {"epic": 0.06, "legendary": 0.08}
const PREFER_NEW := 0.85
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
## This run: where each tier opens, pity, ids found, sets completed, the last pick per kind
var opens := {}
var pity := {}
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
		_art[id] = Art.tex(id) != null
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
	var tex := Art.tex(id)
	if tex:
		var img := tex.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			var r := img.get_used_rect()
			var drawn := maxf(float(r.size.x), float(r.size.y) * 1.4)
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


func start_run() -> void:
	opens.clear()
	for t in TIERS:
		var r: Array = TIER_OPEN[t]
		opens[t] = rng.randf_range(float(r[0]), float(r[1]))
	run_found.clear()
	run_sets.clear()
	last.clear()


## The creature a new LONG or QUICK obstacle wears, or "" when the map has none with art yet
## (the caller then uses its older obstacle list).
func pick(map_id: String, kind: String, score: int) -> String:
	var pools := {}
	for t in TIERS:
		if float(score) < float(opens.get(t, 0.0)):
			continue
		var p := []
		for e in of_map(map_id, kind, t):
			if has_art(String(e["id"])):
				p.append(String(e["id"]))
		if not p.is_empty():
			pools[t] = p
	if pools.is_empty():
		return ""
	var w := {}
	var total := 0.0
	for t in pools:
		var v: float = WEIGHT[t]
		if PITY.has(t):
			var missing := false
			for id in pools[t]:
				if not seen.has(id):
					missing = true
			if missing:
				v += PITY[t] * float(pity.get(map_id + t + kind, 0))
			else:
				v = WEIGHT_FOUND[t]
		w[t] = v
		total += v
	var x := rng.randf() * total
	var tier := ""
	for t in TIERS:
		if not w.has(t):
			continue
		tier = t
		x -= w[t]
		if x <= 0.0:
			break
	for t in PITY:
		if w.has(t):
			pity[map_id + t + kind] = 0 if t == tier else int(pity.get(map_id + t + kind, 0)) + 1
	var ids: Array = pools[tier]
	var fresh := ids.filter(func(i): return not seen.has(i))
	var id := ""
	if not fresh.is_empty() and rng.randf() < PREFER_NEW:
		id = fresh[rng.randi_range(0, fresh.size() - 1)]
	else:
		var others := ids.filter(func(i): return i != last.get(kind, ""))
		if others.is_empty():
			others = ids
		id = others[rng.randi_range(0, others.size() - 1)]
	last[kind] = id
	return id


## The stone passed this creature and landed: count it. Returns true when it is a new find.
func passed(id: String, score: int) -> bool:
	if entry(id).is_empty():
		return false
	var is_new := not seen.has(id)
	seen[id] = int(seen.get(id, 0)) + 1
	if is_new:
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


func load_from(cf: ConfigFile) -> void:
	seen = cf.get_value("album", "seen", {})
	first = cf.get_value("album", "first", {})
	sets_done = {}
	for m in cf.get_value("album", "sets", []):
		sets_done[String(m)] = true


func save_to(cf: ConfigFile) -> void:
	cf.set_value("album", "seen", seen)
	cf.set_value("album", "first", first)
	cf.set_value("album", "sets", sets_done.keys())
