extends RefCounted
## The shop's numbers and saved state: what it sells for real money (diamond packs and the
## lifetime NO ADS), the free diamonds for watching an ad (a few a day), and the gold bundles
## that diamonds buy. All the numbers live at the top. The purchases themselves go through
## scripts/store.gd (Google Play Billing on Android; a stub on desktop and in tests).

const SECTION := "shop"

# ------------------------------------------------------------------ tuning (all numbers here)

## Lifetime NO ADS (non-consumable): no more interstitials after game over. Rewarded ads stay
## (always the player's own choice: revive, x2 gold, free diamonds), as in most games that sell
## a "no ads".
## Offline fallback prices only: on device the live store price is shown. Keep them equal to the
## store tables (App Store Connect / Play Console, US and Turkey).
const NO_ADS := {"id": "no_ads", "usd": 3.99, "try": 119.99}

## Diamond packs (consumable): round amounts, 30 / 35 / 40 / 45 / 50 diamonds per dollar (each step
## about +15%). The shop shows the pack's diamonds and its store price only.
const PACKS := [
	{"id": "dia_30", "dia": 30, "usd": 0.99, "try": 29.99},
	{"id": "dia_70", "dia": 70, "usd": 1.99, "try": 59.99},
	{"id": "dia_200", "dia": 200, "usd": 4.99, "try": 149.99},
	{"id": "dia_450", "dia": 450, "usd": 9.99, "try": 299.99},
	{"id": "dia_1000", "dia": 1000, "usd": 19.99, "try": 599.99},
]

## Free diamonds: one rewarded ad pays AD_DIA, AD_PER_DAY times a day (resets at local midnight,
## like the daily missions and x2)
const AD_DIA := 1
const AD_PER_DAY := 3

## Gold bundles bought with diamonds (fixed amounts, nothing random): 40 / 45 / 50 gold per
## diamond; the $4.99 pack (200) buys the big one, 10,000 gold = the Golden stone
const GOLD_BUNDLES := [
	{"id": "gold_s", "dia": 20, "gold": 800},
	{"id": "gold_m", "dia": 100, "gold": 4500},
	{"id": "gold_l", "dia": 200, "gold": 10000},
]

# ------------------------------------------------------------------ state (saved)

var no_ads := false
var ad_date := ""
var ad_used := 0
## Store purchase tokens already delivered (newest last): a purchase the store reports again
## (consume failed, app killed before it) is never paid twice
var tokens: Array = []
const TOKENS_KEPT := 100


## Delivers a store purchase once per token; returns false only for an unknown product
func grant(product_id: String, token: String, dia) -> bool:
	if product_id == String(NO_ADS["id"]):
		no_ads = true
		return true
	var p := pack(product_id)
	if p.is_empty():
		return false
	if token != "" and tokens.has(token):
		return true
	dia.add(int(p["dia"]))
	if token != "":
		tokens.append(token)
		while tokens.size() > TOKENS_KEPT:
			tokens.pop_front()
	return true


## A count dated after today (the phone's date was moved) stays in force until that day has passed
func ads_left(today: String) -> int:
	return maxi(0, AD_PER_DAY - (ad_used if ad_date >= today else 0))


func use_ad(today: String) -> void:
	if ad_date < today:
		ad_date = today
		ad_used = 0
	ad_used += 1


## Interstitials after game over are allowed only without NO ADS
func interstitials_allowed() -> bool:
	return not no_ads


static func pack(id: String) -> Dictionary:
	for p in PACKS:
		if String(p["id"]) == id:
			return p
	return {}


static func bundle(id: String) -> Dictionary:
	for b in GOLD_BUNDLES:
		if String(b["id"]) == id:
			return b
	return {}


# ------------------------------------------------------------------ save

func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "no_ads", no_ads)
	cf.set_value(SECTION, "ad_date", ad_date)
	cf.set_value(SECTION, "ad_used", ad_used)
	cf.set_value(SECTION, "tokens", tokens)


func load_from(cf: ConfigFile) -> void:
	no_ads = bool(cf.get_value(SECTION, "no_ads", false))
	ad_date = String(cf.get_value(SECTION, "ad_date", ""))
	ad_used = int(cf.get_value(SECTION, "ad_used", 0))
	tokens = Array(cf.get_value(SECTION, "tokens", []))


# ------------------------------------------------------------------ top-up (UNLOCK without enough gold)

## Diamonds that cover `missing` gold when UNLOCK is pressed without enough: the shop's own gold
## bundle rates, smoothly between them (40 gold a diamond for small amounts, rising to 50 at
## 10,000 and above), rounded up. So 800 -> 20, 4,500 -> 103, 10,000 -> 200, and it never gets
## cheaper per gold than the shop's bundles.
const TOPUP_RATE_LOW := 40.0
const TOPUP_RATE_HIGH := 50.0
const TOPUP_LOW_AT := 800.0
const TOPUP_HIGH_AT := 10000.0


static func topup_cost(missing: int) -> int:
	if missing <= 0:
		return 0
	var t := clampf((missing - TOPUP_LOW_AT) / (TOPUP_HIGH_AT - TOPUP_LOW_AT), 0.0, 1.0)
	return int(ceil(missing / lerpf(TOPUP_RATE_LOW, TOPUP_RATE_HIGH, t)))
