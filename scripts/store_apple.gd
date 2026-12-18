extends RefCounted
## Apple In-App Purchase (StoreKit 2) through the "Godot iOS plugin for In-App purchase"
## (hrk4649/godot_ios_plugin_iap, MIT, singleton "IOSInAppPurchase", Godot 4.7). Talks to the
## plugin's singleton directly; used by scripts/store.gd only on an iOS build that has it.
##
## The plugin has one call, request(name, dict) -> 0 when started, and one signal,
## response(name, dict), sent from a StoreKit task (not the main thread), so every answer is
## handed to the main thread first.
##
## Same rule as on Google Play: a purchase is delivered (saved) first and only then finished.
## autoFinish is switched off, so StoreKit keeps a paid but undelivered purchase as "unfinished" and
## hands it back on the next launch (proceedUnfinishedTransactions) or while the app runs
## (startUpdateTask: Ask to Buy approvals, purchases made on another device). The grant callable
## ignores a transaction id it has already delivered, so a purchase seen twice is given once.
##
## NO ADS is restored from Transaction.currentEntitlements on every launch (a reinstall, a second
## device). The RESTORE PURCHASES button first asks AppStore.sync() (Apple may ask for the Apple ID
## password), then reads the entitlements again.

const PLUGIN := "IOSInAppPurchase"
const RETRY_FIRST := 4.0
const RETRY_MAX := 300.0
## Token prefix: Apple transaction ids, kept apart from Play purchase tokens in the save
const TOKEN_PREFIX := "ios-"

var _tree: SceneTree
var _ids: PackedStringArray
var _consumable: PackedStringArray
var _deliver: Callable
var _notify: Callable
var _iap: Object
var _retry := RETRY_FIRST / 2.0
## product id -> localised price ("$0.99", "₺49,99")
var _prices := {}
## product id -> done callable of the purchase in progress
var _waiting := {}
var _restore_waiting: Array = []
## false when the plugin is older than setAutoFinish: StoreKit then finishes before delivery
var _hold := true
## transaction ids finished this session (avoids repeating the call)
var _finished := {}


static func available() -> bool:
	return OS.get_name() == "iOS" and Engine.has_singleton(PLUGIN)


## `iap`: the plugin singleton (tests pass a stand-in)
func _init(tree: SceneTree, ids: PackedStringArray, consumable: PackedStringArray, deliver: Callable, notify: Callable, iap: Object = null) -> void:
	_tree = tree
	_ids = ids
	_consumable = consumable
	_deliver = deliver
	_notify = notify
	_iap = iap if iap else Engine.get_singleton(PLUGIN)


func start() -> void:
	# Connect before startUpdateTask: updates found at once are sent straight away
	_iap.connect("response", _on_response)
	_hold = int(_iap.request("setAutoFinish", {"autoFinish": false})) == 0
	if not _hold:
		print("[store] iOS plugin without setAutoFinish: purchases finish before delivery")
	_iap.request("startUpdateTask", {})
	_ask_products()
	_iap.request("proceedUnfinishedTransactions", {})
	_iap.request("transactionCurrentEntitlements", {})


## Back from the background: anything paid meanwhile, and NO ADS on another device
func refresh() -> void:
	if _prices.is_empty():
		_ask_products()
	_iap.request("proceedUnfinishedTransactions", {})
	_iap.request("transactionCurrentEntitlements", {})


## The game scene is going: forget answers owed to it (their callbacks point at its nodes)
func detach() -> void:
	_waiting.clear()
	_restore_waiting.clear()


func has_product(id: String) -> bool:
	return _prices.has(id)


func price(id: String) -> String:
	return String(_prices.get(id, ""))


func buy(id: String, done: Callable) -> void:
	if not has_product(id) or _waiting.has(id):
		done.call(false)
		return
	_waiting[id] = done
	if int(_iap.request("purchase", {"productID": id})) != 0:
		_waiting.erase(id)
		print("[store] purchase did not start: ", id)
		done.call(false)


func restore(done: Callable) -> void:
	_restore_waiting.append(done)
	if int(_iap.request("appStoreSync", {})) != 0:
		_iap.request("transactionCurrentEntitlements", {})


func _ask_products() -> void:
	_iap.request("products", {"productIDs": Array(_ids)})


func _retry_products() -> void:
	_retry = minf(_retry * 2.0, RETRY_MAX)
	_tree.create_timer(_retry, true, false, true).timeout.connect(func() -> void:
		if _prices.is_empty():
			_ask_products())


# ----------------------------------------------------------------- answers

## Called from a StoreKit thread: hand over to the main thread
func _on_response(name: String, data: Dictionary) -> void:
	_handle_response.call_deferred(name, data)


func _handle_response(name: String, data: Dictionary) -> void:
	var ok := String(data.get("result", "")) == "success"
	match name:
		"products":
			if ok:
				_on_products(data.get("products", []))
			else:
				print("[store] products failed: ", data.get("error", ""))
				_retry_products()
		"purchase":
			_on_purchase(data)
		"transactionCurrentEntitlements":
			_on_entitlements(data.get("transactions", []) if ok else [])
		"appStoreSync":
			if not ok:
				print("[store] App Store sync failed: ", data.get("error", ""))
			# Read what the player owns, synced or not
			_iap.request("transactionCurrentEntitlements", {})
		"finishTransaction":
			if not ok:
				_finished.erase(String(data.get("transactionID", "")))
				print("[store] finish failed: ", data.get("error", ""))


func _on_products(products: Array) -> void:
	_retry = RETRY_FIRST / 2.0
	for p in products:
		var id := String(p.get("id", ""))
		if _ids.has(id):
			_prices[id] = String(p.get("displayPrice", ""))
	# An empty answer is not final: products that were just made ready in App Store Connect can
	# take a while to reach StoreKit, so keep asking (backing off) until prices arrive
	if _prices.is_empty():
		print("[store] no products returned yet")
		_retry_products()
	_notify.call()


func _on_purchase(data: Dictionary) -> void:
	var result := String(data.get("result", ""))
	var id := String(data.get("productID", ""))
	if result == "success":
		var tid := String(data.get("transactionID", ""))
		var given := _give(id, tid)
		_answer(id, given)
		_notify.call()
		return
	if result == "revoked":
		# Refunded: nothing is taken back, the transaction is only closed
		_finish(String(data.get("transactionID", "")))
		return
	# pending (Ask to Buy: delivered when approved), userCancelled, unverified, error, unknown
	if result != "userCancelled" and result != "pending":
		print("[store] purchase %s: %s" % [result, data.get("error", "")])
	if id != "" and _waiting.has(id):
		_answer(id, false)
	elif id == "":
		# An error before StoreKit knew the product: every purchase in progress ends with nothing
		for w in _waiting.keys():
			_answer(String(w), false)


## Delivers one paid transaction, then finishes it; true when the player has it
func _give(id: String, tid: String) -> bool:
	if not _ids.has(id) or tid == "":
		return false
	var given := bool(_deliver.call(id, TOKEN_PREFIX + tid))
	if given:
		_finish(tid)
	return given


func _finish(tid: String) -> void:
	if not _hold or tid == "" or _finished.has(tid):
		return
	_finished[tid] = true
	_iap.request("finishTransaction", {"transactionID": tid})


## Non-consumables the player owns now (NO ADS); consumables are never listed by StoreKit here
func _on_entitlements(transactions: Array) -> void:
	var owned := []
	for t in transactions:
		var id := String(t.get("productID", ""))
		if _consumable.has(id) or not _ids.has(id):
			continue
		if t.has("error") or String(t.get("revocationDate", "")) != "":
			continue
		var tid := String(t.get("originalID", t.get("id", "")))
		if bool(_deliver.call(id, TOKEN_PREFIX + tid)):
			owned.append(id)
	var waiting := _restore_waiting
	_restore_waiting = []
	for done in waiting:
		(done as Callable).call(owned)
	_notify.call()


func _answer(id: String, ok: bool) -> void:
	if _waiting.has(id):
		var done: Callable = _waiting[id]
		_waiting.erase(id)
		done.call(ok)
