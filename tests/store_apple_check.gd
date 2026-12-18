extends SceneTree
## Apple purchases (scripts/store_apple.gd) against a stand-in for the StoreKit 2 plugin: prices,
## a purchase delivered once then finished, cancel / pending / errors giving nothing, a purchase
## that comes back after a relaunch (unfinished) not paid twice, NO ADS restored from the
## entitlements, a refunded NO ADS ignored, and nothing finished before it is delivered.
## Needs no art; run headless:
##   godot --headless --path . --script res://tests/store_apple_check.gd

const StoreApple := preload("res://scripts/store_apple.gd")

## Stand-in for the IOSInAppPurchase singleton: records requests, answers the way the plugin does
class FakeIAP:
	extends Object
	signal response(name: String, data: Dictionary)
	var calls: Array = []
	var auto_finish_supported := true

	func request(name: String, data: Dictionary) -> int:
		calls.append([name, data])
		if name == "setAutoFinish" and not auto_finish_supported:
			return 1
		return 0

	func names() -> Array:
		return calls.map(func(c: Array) -> String: return c[0])

	func finished() -> Array:
		return calls.filter(func(c: Array) -> bool: return c[0] == "finishTransaction") \
			.map(func(c: Array) -> String: return c[1]["transactionID"])

var fails := 0
var given: Array = []
var saved_tokens := {}
var notified := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


## Like main._store_grant + shop.grant: diamonds once per token, NO ADS always true
func _deliver(id: String, token: String) -> bool:
	if id != "no_ads" and saved_tokens.has(token):
		return true
	saved_tokens[token] = true
	given.append(id)
	return true


func _notify() -> void:
	notified += 1


func _initialize() -> void:
	_run.call_deferred()


func _send(iap: FakeIAP, name: String, data: Dictionary) -> void:
	iap.response.emit(name, data)
	# The backend hands answers to the main thread: let the deferred call run
	await process_frame
	await process_frame


func _run() -> void:
	var ids := PackedStringArray(["no_ads", "dia_30", "dia_70", "dia_200", "dia_450", "dia_1000"])
	var cons := PackedStringArray(["dia_30", "dia_70", "dia_200", "dia_450", "dia_1000"])
	var iap := FakeIAP.new()
	var s = StoreApple.new(self, ids, cons, _deliver, _notify, iap)
	s.start()
	var n: Array = iap.names()
	_ok(n[0] == "setAutoFinish" and iap.calls[0][1]["autoFinish"] == false, "auto finish switched off first")
	_ok(n.find("startUpdateTask") > 0 and n.has("products") and n.has("proceedUnfinishedTransactions")
		and n.has("transactionCurrentEntitlements"), "start: updates, products, unfinished, entitlements")
	_ok(Array(iap.calls[n.find("products")][1]["productIDs"]) == Array(ids), "all 6 product ids asked")

	await _send(iap, "products", {"result": "success", "products": [
		{"id": "no_ads", "displayPrice": "$4.99"}, {"id": "dia_30", "displayPrice": "₺49,99"},
		{"id": "other", "displayPrice": "$1"}]})
	_ok(s.has_product("dia_30") and s.price("dia_30") == "₺49,99" and s.price("no_ads") == "$4.99", "store prices kept")
	_ok(not s.has_product("other") and not s.has_product("dia_70"), "unknown / missing products not sold")
	_ok(notified >= 1, "shop told about prices")

	# --- a purchase: delivered, answered true, then finished
	var answers: Array = []
	s.buy("dia_30", func(ok: bool) -> void: answers.append(ok))
	_ok(iap.calls[-1][0] == "purchase" and iap.calls[-1][1]["productID"] == "dia_30", "purchase asked")
	await _send(iap, "purchase", {"result": "success", "productID": "dia_30", "transactionID": "1001"})
	_ok(answers == [true] and given == ["dia_30"], "purchase delivered and answered")
	_ok(iap.finished() == ["1001"], "finished after delivery")

	# --- the same transaction again after a relaunch: not paid twice, finish asked again is skipped
	await _send(iap, "purchase", {"result": "success", "productID": "dia_30", "transactionID": "1001"})
	_ok(given == ["dia_30"], "same transaction not paid twice")
	_ok(iap.finished() == ["1001"], "finish not repeated in one session")
	# a relaunch = a new backend on a new plugin instance; the save still knows the transaction
	var iap2 := FakeIAP.new()
	var s2 = StoreApple.new(self, ids, cons, _deliver, _notify, iap2)
	s2.start()
	await _send(iap2, "purchase", {"result": "success", "productID": "dia_30", "transactionID": "1001"})
	_ok(given == ["dia_30"] and iap2.finished() == ["1001"], "after relaunch: given once, finished then")

	# --- cancel, pending, error: nothing given, answered false
	answers.clear()
	s.buy("dia_30", func(ok: bool) -> void: answers.append(ok))
	await _send(iap, "purchase", {"result": "userCancelled", "productID": "dia_30"})
	s.buy("no_ads", func(ok: bool) -> void: answers.append(ok))
	await _send(iap, "purchase", {"result": "pending", "productID": "no_ads"})
	s.buy("dia_30", func(ok: bool) -> void: answers.append(ok))
	await _send(iap, "purchase", {"result": "error", "error": "network"})
	_ok(answers == [false, false, false] and given == ["dia_30"], "cancel / pending / error give nothing")

	# --- Ask to Buy approved later (update task): delivered without a waiting button
	await _send(iap, "purchase", {"result": "success", "productID": "no_ads", "transactionID": "2001"})
	_ok(given.has("no_ads") and iap.finished().has("2001"), "approved later: NO ADS delivered + finished")

	# --- a product not sold here is never delivered or finished
	await _send(iap, "purchase", {"result": "success", "productID": "other", "transactionID": "3001"})
	_ok(not given.has("other") and not iap.finished().has("3001"), "unknown product left alone")

	# --- buy while one is in progress / unknown product: false at once
	answers.clear()
	s.buy("dia_70", func(ok: bool) -> void: answers.append(ok))
	_ok(answers == [false], "product without a price can't be bought")

	# --- entitlements: NO ADS restored, a refunded one and consumables ignored
	given.clear()
	var restored: Array = []
	s.restore(func(owned: Array) -> void: restored.append(owned))
	_ok(iap.calls[-1][0] == "appStoreSync", "RESTORE asks App Store sync")
	await _send(iap, "appStoreSync", {"result": "success"})
	_ok(iap.calls[-1][0] == "transactionCurrentEntitlements", "then reads entitlements")
	await _send(iap, "transactionCurrentEntitlements", {"result": "success", "transactions": [
		{"productID": "no_ads", "id": "2001", "originalID": "2001"},
		{"productID": "dia_30", "id": "1001", "originalID": "1001"}]})
	_ok(restored == [["no_ads"]] and given == ["no_ads"], "NO ADS restored, consumables skipped")
	given.clear()
	await _send(iap, "transactionCurrentEntitlements", {"result": "success", "transactions": [
		{"productID": "no_ads", "id": "2001", "originalID": "2001", "revocationDate": "2027-01-01"}]})
	_ok(given.is_empty(), "refunded NO ADS not restored")
	# a failed sync still reads entitlements (offline, cancelled Apple ID prompt)
	var before: int = iap.calls.size()
	await _send(iap, "appStoreSync", {"result": "error", "error": "cancelled"})
	_ok(iap.calls.size() == before + 1 and iap.calls[-1][0] == "transactionCurrentEntitlements", "failed sync still reads entitlements")

	# --- products request failed: retried later, not at once
	var iap3 := FakeIAP.new()
	var s3 = StoreApple.new(self, ids, cons, _deliver, _notify, iap3)
	s3.start()
	await _send(iap3, "products", {"result": "error", "error": "offline"})
	_ok(iap3.names().count("products") == 1, "failed products: retry waits")
	# --- the store answers with no products (not live in StoreKit yet): asked again later
	var iap5 := FakeIAP.new()
	var s5 = StoreApple.new(self, ids, cons, _deliver, _notify, iap5)
	s5.start()
	await _send(iap5, "products", {"result": "success", "products": []})
	_ok(iap5.names().count("products") == 1 and not s5.has_product("dia_30"), "empty products: retry waits")
	await create_timer(4.5).timeout
	_ok(iap5.names().count("products") == 2, "empty products: asked again")
	await _send(iap5, "products", {"result": "success", "products": [{"id": "dia_30", "displayPrice": "$0.99"}]})
	_ok(s5.has_product("dia_30"), "late products: price shown")

	# --- an older plugin without setAutoFinish: purchases still delivered, never finished by us
	var old := FakeIAP.new()
	old.auto_finish_supported = false
	var s4 = StoreApple.new(self, ids, cons, _deliver, _notify, old)
	s4.start()
	await _send(old, "purchase", {"result": "success", "productID": "dia_200", "transactionID": "4001"})
	_ok(given.has("dia_200") and old.finished().is_empty(), "old plugin: delivered, finish left to StoreKit")

	for o in [iap, iap2, iap3, iap5, old]:
		o.free()
	print("store_apple_check: %s" % ("ALL PASS" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
