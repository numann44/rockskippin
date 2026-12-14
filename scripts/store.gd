extends RefCounted
## In-app purchases. STUB: no billing is wired yet. Google Play Billing (Android) and StoreKit
## (iOS) need a Godot plugin built on the Mac, the products created in Play Console and App Store
## Connect, and (Google) the app uploaded to a test track. Until then every purchase succeeds
## after a short pause, as if the store sheet had been confirmed.
##
## Real flow later: query product details on start (the store returns each product's localised
## price string, which the shop must show as is), buy(), then acknowledge/finish the purchase
## only after the reward was saved. NO ADS is non-consumable and must come back with restore().

## STUB: seconds the fake store sheet takes
const STUB_DELAY := 0.5
## STUB: which price list to show (the real store gives the player's own currency). Tests set
## it with --currency=try
static var currency := "usd"


## The price text shown on a product's button: the store's localised string once billing is in
static func price_text(product: Dictionary) -> String:
	if currency == "try":
		return "₺%s" % ("%.2f" % float(product["try"])).replace(".", ",")
	return "$%.2f" % float(product["usd"])


## Buys `product_id`, then calls done(true) when paid or done(false) when cancelled/failed.
static func buy(tree: SceneTree, product_id: String, done: Callable) -> void:
	print("[store] STUB purchase: ", product_id)
	tree.create_timer(STUB_DELAY, true, false, true).timeout.connect(func() -> void: done.call(true))


## Asks the store for the player's non-consumables (NO ADS); calls done(ids)
static func restore(tree: SceneTree, done: Callable) -> void:
	print("[store] STUB restore")
	tree.create_timer(STUB_DELAY, true, false, true).timeout.connect(func() -> void: done.call([]))
