extends RefCounted
## Google Play Billing through the GodotGooglePlayBilling plugin (godot-sdk-integrations, 3.x,
## Play Billing Library 9). Talks to the plugin's Android singleton directly, so the game compiles
## without the plugin's GDScript files; used by scripts/store.gd only when the singleton exists.
##
## - connect, then ask for the products' details (localised prices) and the purchases the player
##   already owns (restores NO ADS on a reinstall, delivers anything paid but not delivered yet)
## - a purchase is delivered only in PURCHASED state (a PENDING one waits for its update), then
##   consumed (diamond packs) or acknowledged (NO ADS); Google refunds purchases not acknowledged
##   within 3 days, so delivery always comes first and the ack right after
## - the connection is retried with a growing wait when it drops

const PLUGIN := "GodotGooglePlayBilling"

## BillingResponseCode values used here
const OK := 0
const USER_CANCELED := 1
const ITEM_ALREADY_OWNED := 7
## PurchaseState
const PURCHASED := 1
const PENDING := 2

var _tree: SceneTree
var _ids: PackedStringArray
var _consumable: PackedStringArray
var _deliver: Callable
var _notify: Callable
var _billing: Object
var _connected := false
var _retry := 2.0
## product id -> formatted price
var _prices := {}
## product id -> done callable of the purchase in progress
var _waiting := {}
var _restore_waiting: Array = []
## tokens already consumed/acknowledged this session (avoids repeating the call)
var _finished := {}


static func available() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton(PLUGIN)


func _init(tree: SceneTree, ids: PackedStringArray, consumable: PackedStringArray, deliver: Callable, notify: Callable) -> void:
	_tree = tree
	_ids = ids
	_consumable = consumable
	_deliver = deliver
	_notify = notify
	_billing = Engine.get_singleton(PLUGIN)


func start() -> void:
	_billing.initPlugin()
	_billing.connect("connected", _on_connected)
	_billing.connect("disconnected", _on_disconnected)
	_billing.connect("connect_error", _on_connect_error)
	_billing.connect("query_product_details_response", _on_details)
	_billing.connect("query_purchases_response", _on_purchases)
	_billing.connect("on_purchase_updated", _on_purchase_updated)
	_billing.connect("consume_purchase_response", _on_finish_response)
	_billing.connect("acknowledge_purchase_response", _on_finish_response)
	_billing.startConnection()


func refresh() -> void:
	if _connected:
		_billing.queryPurchases("inapp", false)
	else:
		_billing.startConnection()


## The game scene is going: forget answers owed to it (their callbacks point at its nodes)
func detach() -> void:
	_waiting.clear()
	_restore_waiting.clear()


func has_product(id: String) -> bool:
	return _connected and _prices.has(id)


func price(id: String) -> String:
	return String(_prices.get(id, ""))


func buy(id: String, done: Callable) -> void:
	if not has_product(id) or _waiting.has(id):
		done.call(false)
		return
	_waiting[id] = done
	var r: Dictionary = _billing.purchase(id, "", "", false)
	var code := int(r.get("response_code", -1))
	if code != OK:
		_waiting.erase(id)
		if code == ITEM_ALREADY_OWNED:
			# NO ADS bought before (another device, a reinstall): bring it back
			restore(func(owned: Array) -> void: done.call(owned.has(id)))
			return
		print("[store] purchase did not start: ", r.get("debug_message", code))
		done.call(false)


func restore(done: Callable) -> void:
	if not _connected:
		done.call([])
		_billing.startConnection()
		return
	_restore_waiting.append(done)
	_billing.queryPurchases("inapp", false)


# ----------------------------------------------------------------- connection

func _on_connected() -> void:
	_connected = true
	_retry = 2.0
	_billing.queryProductDetails(_ids, "inapp")
	_billing.queryPurchases("inapp", false)


func _on_disconnected() -> void:
	_connected = false
	_reconnect_later()


func _on_connect_error(code: int, msg: String) -> void:
	_connected = false
	print("[store] billing connect error %d: %s" % [code, msg])
	_reconnect_later()


func _reconnect_later() -> void:
	_retry = minf(_retry * 2.0, 300.0)
	_tree.create_timer(_retry, true, false, true).timeout.connect(func() -> void:
		if not _connected:
			_billing.startConnection())


# ----------------------------------------------------------------- results

func _on_details(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != OK:
		print("[store] product details failed: ", r.get("debug_message", ""))
		return
	for d in r.get("product_details", []):
		var offers = d.get("one_time_purchase_offer_details_list", null)
		if offers is Array and not (offers as Array).is_empty():
			_prices[String(d.get("product_id", ""))] = String(offers[0].get("formatted_price", ""))
	_notify.call()


func _on_purchases(r: Dictionary) -> void:
	var owned := []
	if int(r.get("response_code", -1)) == OK:
		for p in r.get("purchases", []):
			owned.append_array(_handle(p))
	var waiting := _restore_waiting
	_restore_waiting = []
	for done in waiting:
		(done as Callable).call(owned)
	_notify.call()


func _on_purchase_updated(r: Dictionary) -> void:
	var code := int(r.get("response_code", -1))
	if code == OK:
		for p in r.get("purchases", []):
			var got := _handle(p)
			for id in p.get("product_ids", []):
				_answer(String(id), got.has(String(id)))
	else:
		if code != USER_CANCELED:
			print("[store] purchase failed %d: %s" % [code, r.get("debug_message", "")])
		# Cancelled or failed: every purchase in progress ends with nothing given
		for id in _waiting.keys():
			_answer(String(id), false)
	_notify.call()


func _answer(id: String, ok: bool) -> void:
	if _waiting.has(id):
		var done: Callable = _waiting[id]
		_waiting.erase(id)
		done.call(ok)


## Delivers one purchase if it is paid; returns the product ids it holds that the player owns
func _handle(p: Dictionary) -> Array:
	var owned := []
	if int(p.get("purchase_state", 0)) != PURCHASED:
		# PENDING (cash payment, parent approval...): delivered when its update comes
		return owned
	var token := String(p.get("purchase_token", ""))
	var all_given := true
	for id in p.get("product_ids", []):
		var pid := String(id)
		if _deliver.call(pid, token):
			owned.append(pid)
		else:
			all_given = false
	if not all_given or token == "" or _finished.has(token):
		return owned
	var consumable := false
	for id in p.get("product_ids", []):
		if _consumable.has(String(id)):
			consumable = true
	if consumable:
		_finished[token] = true
		_billing.consumePurchase(token)
	elif not bool(p.get("is_acknowledged", false)):
		_finished[token] = true
		_billing.acknowledgePurchase(token)
	return owned


func _on_finish_response(r: Dictionary) -> void:
	if int(r.get("response_code", -1)) != OK:
		# Tried again on the next purchases query (next launch or resume)
		_finished.erase(String(r.get("token", "")))
		print("[store] consume/acknowledge failed: ", r.get("debug_message", ""))
