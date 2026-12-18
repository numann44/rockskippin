extends RefCounted
## The real ads: Google AdMob through the Poing Studios plugin (addons/admob, v5.1.0). Used by
## scripts/ads.gd only on a phone build that has the plugin's native part compiled in.
##
## Order at launch (Google's rules): consent info update (UMP) -> consent form if required ->
## SDK start -> one rewarded ad per placement + one interstitial loaded and kept ready. A used or
## failed ad loads again; failed loads retry with a growing wait (offline: up to 5 minutes).
## Not child-directed (13+); no content rating limit (account level, user's choice).

const RETRY_FIRST := 15.0
const RETRY_MAX := 300.0
## Smooth start on weak phones (2026-12-18): loading an ad builds a web view and keeps the CPU busy
## for a moment. So the SDK starts a little after launch, ads load one at a time with a pause in
## between, and only the CONTINUE ad may load while a run is being played (the others wait for the
## menu or the game over card).
const START_DELAY := 1.5
const LOAD_GAP := 2.0
const BUSY_WAIT := 3.0
## True while a run is being played (set by scripts/ads.gd from main)
var busy := Callable()
## Placements waiting for their turn to load, in order
var _queue: Array[String] = []
var _pump_waiting := false

var _tree: SceneTree
var _units: Dictionary
var _can_request := false
var _sdk_started := false
var _consent_busy := false
## placement -> RewardedAd (loaded) ; placement -> true while loading
var _rewarded := {}
var _loading := {}
var _retry := {}
var _interstitial: InterstitialAd = null
var _showing := false


static func available() -> bool:
	return Engine.has_singleton("PoingGodotAdMob")


func _init(tree: SceneTree, units: Dictionary) -> void:
	_tree = tree
	_units = units


func start() -> void:
	_tree.create_timer(START_DELAY, true, false, true).timeout.connect(_update_consent)


func on_resume() -> void:
	if not _can_request:
		_update_consent()
	elif _sdk_started:
		_load_all()


# ----------------------------------------------------------------- consent (UMP)

func _update_consent() -> void:
	if _consent_busy:
		return
	_consent_busy = true
	var req := ConsentRequestParameters.new()
	# Not a children's game: users are not treated as under the age of consent
	req.tag_for_under_age_of_consent = false
	UserMessagingPlatform.consent_information.update(req, _on_consent_updated, _on_consent_failed)


func _on_consent_updated() -> void:
	var info := UserMessagingPlatform.consent_information
	if info.get_is_consent_form_available() and info.get_consent_status() == ConsentInformation.ConsentStatus.REQUIRED:
		UserMessagingPlatform.load_consent_form(func(form: ConsentForm) -> void:
			form.show(func(_err: FormError) -> void:
				_consent_busy = false
				_after_consent()),
			func(_err: FormError) -> void:
				_consent_busy = false
				_after_consent())
		return
	_consent_busy = false
	_after_consent()


## Offline and the like: the choice saved on an earlier launch still counts
func _on_consent_failed(err: FormError) -> void:
	_consent_busy = false
	print("[ads] consent update failed: ", err.message if err else "?")
	_after_consent()


func _after_consent() -> void:
	var s := UserMessagingPlatform.consent_information.get_consent_status()
	_can_request = s == ConsentInformation.ConsentStatus.OBTAINED or s == ConsentInformation.ConsentStatus.NOT_REQUIRED
	if _can_request:
		_start_sdk()


func privacy_options_required() -> bool:
	return UserMessagingPlatform.consent_information.get_privacy_options_requirement_status() \
		== ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED


func show_privacy_options(done: Callable) -> void:
	UserMessagingPlatform.show_privacy_options_form(func(_err: FormError) -> void:
		_after_consent()
		done.call())


# ----------------------------------------------------------------- SDK + loads

func _start_sdk() -> void:
	if _sdk_started:
		_load_all()
		return
	_sdk_started = true
	var cfg := RequestConfiguration.new()
	cfg.tag_for_child_directed_treatment = RequestConfiguration.TagForChildDirectedTreatment.FALSE
	cfg.tag_for_under_age_of_consent = RequestConfiguration.TagForUnderAgeOfConsent.FALSE
	MobileAds.set_request_configuration(cfg)
	var listener := OnInitializationCompleteListener.new()
	listener.on_initialization_complete = func(_status: InitializationStatus) -> void: _load_all()
	MobileAds.initialize(listener)


func _load_all() -> void:
	for p in ["revive", "double_gold", "shop_diamond"]:
		_load_rewarded(p)
	_load_interstitial()


## Puts a rewarded placement in line to load (one load runs at a time, see LOAD_GAP)
func _load_rewarded(placement: String) -> void:
	if not _can_request or _rewarded.has(placement) or _loading.has(placement):
		return
	_enqueue(placement)


func _load_interstitial() -> void:
	if not _can_request or _interstitial != null or _loading.has("game_over"):
		return
	_enqueue("game_over")


func _enqueue(placement: String) -> void:
	if not placement in _queue:
		_queue.append(placement)
	_pump()


## Starts the next load in line when nothing is loading; CONTINUE's ad goes first and is the only
## one allowed while a run is being played
func _pump() -> void:
	if _pump_waiting or not _loading.is_empty() or _queue.is_empty() or _showing:
		return
	var next: String = "revive" if "revive" in _queue else _queue[0]
	if next != "revive" and busy.is_valid() and busy.call():
		_wait_then_pump(BUSY_WAIT)
		return
	_queue.erase(next)
	if next == "game_over":
		_start_interstitial()
	else:
		_start_rewarded(next)


func _wait_then_pump(wait: float) -> void:
	_pump_waiting = true
	_tree.create_timer(wait, true, false, true).timeout.connect(func() -> void:
		_pump_waiting = false
		_pump())


## A load ended (loaded or failed): the next one starts after a pause
func _load_ended() -> void:
	_wait_then_pump(LOAD_GAP)


func _start_rewarded(placement: String) -> void:
	if not _can_request or _rewarded.has(placement) or _loading.has(placement):
		_pump()
		return
	_loading[placement] = true
	var cb := RewardedAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: RewardedAd) -> void:
		_loading.erase(placement)
		_retry.erase(placement)
		_rewarded[placement] = ad
		_load_ended()
	cb.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		_loading.erase(placement)
		print("[ads] rewarded %s failed to load: %s" % [placement, err.message if err else "?"])
		_retry_later(placement, func() -> void: _load_rewarded(placement))
		_load_ended()
	RewardedAdLoader.new().load(String(_units[placement]), AdRequest.new(), cb)


func _start_interstitial() -> void:
	if not _can_request or _interstitial != null or _loading.has("game_over"):
		_pump()
		return
	_loading["game_over"] = true
	var cb := InterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad: InterstitialAd) -> void:
		_loading.erase("game_over")
		_retry.erase("game_over")
		_interstitial = ad
		_load_ended()
	cb.on_ad_failed_to_load = func(err: LoadAdError) -> void:
		_loading.erase("game_over")
		print("[ads] interstitial failed to load: ", err.message if err else "?")
		_retry_later("game_over", _load_interstitial)
		_load_ended()
	InterstitialAdLoader.new().load(String(_units["game_over"]), AdRequest.new(), cb)


func _retry_later(key: String, again: Callable) -> void:
	var wait := float(_retry.get(key, RETRY_FIRST / 2.0)) * 2.0
	wait = minf(wait, RETRY_MAX)
	_retry[key] = wait
	_tree.create_timer(wait, true, false, true).timeout.connect(again)


# ----------------------------------------------------------------- show

func rewarded_ready(placement: String) -> bool:
	return _can_request and _rewarded.has(placement) and not _showing


func interstitial_ready() -> bool:
	return _can_request and _interstitial != null and not _showing


func show_rewarded(placement: String, done: Callable) -> void:
	if not rewarded_ready(placement):
		_load_rewarded(placement)
		done.call(false)
		return
	var ad: RewardedAd = _rewarded[placement]
	_rewarded.erase(placement)
	_showing = true
	var state := {"earned": false, "ended": false}
	var finish := func() -> void:
		if state["ended"]:
			return
		state["ended"] = true
		_showing = false
		ad.destroy()
		_load_rewarded(placement)
		done.call(bool(state["earned"]))
	# The reward callback may come just after the close: wait a moment before deciding
	ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
		_tree.create_timer(0.3, true, false, true).timeout.connect(finish)
	ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void: finish.call()
	var reward := OnUserEarnedRewardListener.new()
	reward.on_user_earned_reward = func(_item: RewardedItem) -> void: state["earned"] = true
	ad.show(reward)


func show_interstitial(done: Callable) -> void:
	if not interstitial_ready():
		_load_interstitial()
		done.call(false)
		return
	var ad := _interstitial
	_interstitial = null
	_showing = true
	var state := {"ended": false, "shown": false}
	var finish := func() -> void:
		if state["ended"]:
			return
		state["ended"] = true
		_showing = false
		ad.destroy()
		_load_interstitial()
		done.call(bool(state["shown"]))
	ad.full_screen_content_callback.on_ad_showed_full_screen_content = func() -> void: state["shown"] = true
	ad.full_screen_content_callback.on_ad_dismissed_full_screen_content = func() -> void:
		state["shown"] = true
		finish.call()
	ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void: finish.call()
	ad.show()
