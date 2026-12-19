extends RefCounted
## Ads: every ad in the game goes through here.
##   rewarded      "revive" (CONTINUE? after a sink), "double_gold" (x2 on the game over card),
##                 "shop_diamond" (the shop's FREE diamond)
##   interstitial  "game_over" (on leaving a game over card; when: scripts/ad_rules.gd)
##
## Two backends:
##   - AdMob (scripts/ads_admob.gd) on a phone build that has the AdMob plugin
##     (addons/admob, Poing Studios) compiled in. It runs Google's consent form (UMP) first, then
##     starts the SDK and keeps one ad of each kind loaded.
##   - STUB everywhere else (desktop, tests, the cloud test APKs without the plugin): a rewarded ad
##     is "watched" after a short pause and an interstitial is only counted.
##
## Ad unit ids: Google's TEST units unless the build is a release export with the custom feature
## "live_ads" (set only in the store export preset), so test phones never load real ads.
## Command line: --ads-offline makes the stub behave as if no ad could load (buttons dim/hide).

const AdmobBackend := preload("res://scripts/ads_admob.gd")
const Analytics := preload("res://scripts/analytics.gd")

## STUB: seconds the fake ad takes before the reward
const STUB_DELAY := 0.4

## Real AdMob ad units (AdMob account, apps "rockskippin", created 2026-12-12)
const LIVE_UNITS := {
	"Android": {
		"revive": "ca-app-pub-8171881453195652/9552001354",
		"double_gold": "ca-app-pub-8171881453195652/8458411534",
		"shop_diamond": "ca-app-pub-8171881453195652/6799491720",
		"game_over": "ca-app-pub-8171881453195652/9579921511",
	},
	"iOS": {
		"revive": "ca-app-pub-8171881453195652/8047347996",
		"double_gold": "ca-app-pub-8171881453195652/8545720642",
		"shop_diamond": "ca-app-pub-8171881453195652/7445524837",
		"game_over": "ca-app-pub-8171881453195652/7286423952",
	},
}

## Google's sample units: always serve test ads, safe to tap
const TEST_UNITS := {
	"Android": {"rewarded": "ca-app-pub-3940256099942544/5224354917", "interstitial": "ca-app-pub-3940256099942544/1033173712"},
	"iOS": {"rewarded": "ca-app-pub-3940256099942544/1712485313", "interstitial": "ca-app-pub-3940256099942544/4411468910"},
}

const REWARDED := ["revive", "double_gold", "shop_diamond"]
const INTERSTITIAL := "game_over"

static var _backend = null
static var _started := false
## STUB: behave as if no ad could load (--ads-offline)
static var stub_offline := false
## STUB: interstitials "shown" so far (tests read it)
static var stub_interstitials := 0
## Unix time a full-screen ad last closed (any kind); main hands it to AdRules
static var last_full_screen_at := 0.0


## Starts ads once, at launch: the consent form where the law needs one, then the SDK and the
## first loads. Safe to call again (does nothing).
static func start(tree: SceneTree, busy := Callable()) -> void:
	if _started:
		return
	_started = true
	if "--ads-offline" in OS.get_cmdline_user_args():
		stub_offline = true
	if AdmobBackend.available():
		_backend = AdmobBackend.new(tree, _units())
		_backend.busy = busy
		_backend.start()
	else:
		print("[ads] STUB (no AdMob plugin in this build)")


## Back from the background: retry what failed while offline (consent, loads)
static func on_resume() -> void:
	if _backend:
		_backend.on_resume()


## True when real ads run (a phone build with the plugin)
static func is_live() -> bool:
	return _backend != null


## True when the real store units are used (release export with the "live_ads" feature)
static func live_units() -> bool:
	return not OS.is_debug_build() and OS.has_feature("live_ads")


static func _units() -> Dictionary:
	var os_name := "iOS" if OS.get_name() == "iOS" else "Android"
	if live_units():
		return LIVE_UNITS[os_name]
	var t: Dictionary = TEST_UNITS[os_name]
	var u := {}
	for p in REWARDED:
		u[p] = t["rewarded"]
	u[INTERSTITIAL] = t["interstitial"]
	return u


## True when a rewarded ad for `placement` can show right now (loaded, consent done). Buttons
## that need an ad are dimmed or hidden while this is false (offline, nothing loaded yet).
static func rewarded_ready(placement: String) -> bool:
	if _backend:
		return _backend.rewarded_ready(placement)
	return not stub_offline


## Shows a rewarded ad for `placement`, then calls done(true) when the reward is earned or
## done(false) when the ad failed or was closed early.
static func show_rewarded(tree: SceneTree, placement: String, done_cb: Callable) -> void:
	var done := func(earned: bool) -> void:
		if earned:
			Analytics.log_event("ad_reward", {"placement": placement})
		done_cb.call(earned)
	if _backend:
		_backend.show_rewarded(placement, func(earned: bool) -> void:
			last_full_screen_at = Time.get_unix_time_from_system()
			done.call(earned))
		return
	# STUB: no real ad, the reward is earned unless "offline"
	print("[ads] STUB rewarded ad: ", placement)
	var ok := not stub_offline
	tree.create_timer(STUB_DELAY, true, false, true).timeout.connect(func() -> void:
		if ok:
			last_full_screen_at = Time.get_unix_time_from_system()
		done.call(ok))


static func interstitial_ready() -> bool:
	if _backend:
		return _backend.interstitial_ready()
	return not stub_offline


## Shows the game over interstitial if one is loaded; done(shown) is called once it closed (or
## at once when nothing could show). The caller decides WHEN (scripts/ad_rules.gd).
static func show_interstitial(tree: SceneTree, done_cb: Callable) -> void:
	var done := func(shown: bool) -> void:
		if shown:
			Analytics.log_event("ad_interstitial", {"placement": INTERSTITIAL})
		done_cb.call(shown)
	if _backend:
		if not _backend.interstitial_ready():
			done.call(false)
			return
		_backend.show_interstitial(func(shown: bool) -> void:
			if shown:
				last_full_screen_at = Time.get_unix_time_from_system()
			done.call(shown))
		return
	if stub_offline:
		done.call(false)
		return
	stub_interstitials += 1
	print("[ads] STUB interstitial #", stub_interstitials)
	last_full_screen_at = Time.get_unix_time_from_system()
	tree.create_timer(0.05, true, false, true).timeout.connect(func() -> void: done.call(true))


## True when the player must be able to change their ad consent (EEA/UK, from Google's consent
## SDK): SETTINGS then shows an AD CHOICES button
static func privacy_options_required() -> bool:
	if _backend:
		return _backend.privacy_options_required()
	return "--privacy-options" in OS.get_cmdline_user_args()


## Opens Google's consent form again so the player can change their choice
static func show_privacy_options(done: Callable) -> void:
	if _backend:
		_backend.show_privacy_options(done)
		return
	print("[ads] STUB privacy options form")
	done.call()
