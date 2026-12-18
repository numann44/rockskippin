extends RefCounted
## In-app purchases: diamond packs (consumable) and the lifetime NO ADS (non-consumable).
##
## Backends:
##   - Google Play Billing (scripts/store_play.gd) on an Android build that has the
##     GodotGooglePlayBilling plugin compiled in (products made in Play Console, app on a test track)
##   - Apple In-App Purchase, StoreKit 2 (scripts/store_apple.gd) on an iOS build that has the
##     IOSInAppPurchase plugin (products made in App Store Connect, same ids)
##   - STUB everywhere else (desktop, tests, the cloud test APKs): every purchase succeeds after a
##     short pause, as if the store sheet had been confirmed.
##
## Rewards are given in ONE place, the grant callable main passes to start(): it gets
## (product_id, token) and returns true once the reward is saved (or was already given for that
## token). Only then is a consumable consumed / NO ADS acknowledged (Apple: the transaction finished), so a purchase that arrives
## late (pending payment, app killed mid-purchase) is still delivered on the next launch, and
## never twice. A cancelled or failed purchase grants nothing.
##
## Command line: --currency=try shows the stub's Turkish prices; --store-offline makes the stub
## behave as if the store could not be reached.

const PlayBackend := preload("res://scripts/store_play.gd")
const AppleBackend := preload("res://scripts/store_apple.gd")

## STUB: seconds the fake store sheet takes
const STUB_DELAY := 0.5
## STUB: which price list to show (the real store gives the player's own currency)
static var currency := "usd"
static var stub_offline := false

static var _backend = null
static var _grant: Callable
static var _started := false
## Called with no arguments whenever prices or ownership change (the shop refreshes)
static var changed: Callable


## Starts billing once, at launch. grant(product_id, token) -> bool delivers a purchase.
static func start(tree: SceneTree, grant: Callable) -> void:
	_grant = grant
	if _started:
		return
	_started = true
	if "--store-offline" in OS.get_cmdline_user_args():
		stub_offline = true
	if PlayBackend.available():
		_backend = PlayBackend.new(tree, _all_ids(), _consumable_ids(), _deliver, _notify)
		_backend.start()
	elif AppleBackend.available():
		_backend = AppleBackend.new(tree, _all_ids(), _consumable_ids(), _deliver, _notify)
		_backend.start()
	else:
		print("[store] STUB (no billing plugin in this build)")


## Drops the callbacks into the game scene (called when it is freed). Static vars outlive
## every node, and a static Callable bound to a freed node crashes the engine at exit.
static func detach() -> void:
	_grant = Callable()
	changed = Callable()
	if _backend:
		_backend.detach()


## Back from the background: pick up purchases finished meanwhile (pending payments)
static func on_resume() -> void:
	if _backend:
		_backend.refresh()


static func is_live() -> bool:
	return _backend != null


static func _all_ids() -> PackedStringArray:
	var Shop = load("res://scripts/shop.gd")
	var ids := PackedStringArray([String(Shop.NO_ADS["id"])])
	for p in Shop.PACKS:
		ids.append(String(p["id"]))
	return ids


static func _consumable_ids() -> PackedStringArray:
	var Shop = load("res://scripts/shop.gd")
	var ids := PackedStringArray()
	for p in Shop.PACKS:
		ids.append(String(p["id"]))
	return ids


static func _deliver(product_id: String, token: String) -> bool:
	if not _grant.is_valid():
		return false
	return bool(_grant.call(product_id, token))


static func _notify() -> void:
	if changed.is_valid():
		changed.call()


## True when `product_id` can be bought right now (store reached, product known)
static func can_buy(product_id: String) -> bool:
	if _backend:
		return _backend.has_product(product_id)
	return not stub_offline


## The price text shown on a product's button: the store's own localised string (the player's
## currency and tax), or the stub's list
static func price_text(product: Dictionary) -> String:
	if _backend:
		var p: String = _backend.price(String(product["id"]))
		if p != "":
			return p
		return "..."
	if currency == "try":
		return "₺%s" % ("%.2f" % float(product["try"])).replace(".", ",")
	return "$%.2f" % float(product["usd"])


## Buys `product_id`, then calls done(true) once the reward was delivered (through the grant
## callable) or done(false) when cancelled, failed or still pending.
static func buy(tree: SceneTree, product_id: String, done: Callable) -> void:
	if _backend:
		_backend.buy(product_id, done)
		return
	print("[store] STUB purchase: ", product_id)
	var ok := not stub_offline
	tree.create_timer(STUB_DELAY, true, false, true).timeout.connect(func() -> void:
		if not ok:
			done.call(false)
			return
		done.call(_deliver(product_id, "stub-%d-%d" % [Time.get_ticks_usec(), randi()])))


## Asks the store for the player's non-consumables (NO ADS); calls done(ids). Anything owned but
## not yet delivered is delivered through the grant callable first.
static func restore(tree: SceneTree, done: Callable) -> void:
	if _backend:
		_backend.restore(done)
		return
	print("[store] STUB restore")
	tree.create_timer(STUB_DELAY, true, false, true).timeout.connect(func() -> void: done.call([]))
