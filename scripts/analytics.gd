extends RefCounted
## Analytics: the few game events sent to Google Analytics for Firebase (project "rock-skippin").
##
## Firebase itself counts users, sessions, retention, countries, first opens, in-app purchases and
## (through the AdMob link) ad impressions; nothing here is needed for those. The game only adds:
##   run_start      map, stone
##   run_end        map, stone, score, skips, score_band, new_best (0/1), revived (0/1)
##   unlock         kind ("map" or "stone"), item, currency ("gold" or "diamond")
##   ad_reward      placement ("revive", "double_gold", "shop_diamond")
##   ad_interstitial placement ("game_over")
##   mission_collect kind ("daily" or "diamond")
## No names, no free text, nothing that identifies a player. Callers skip test runs (--demo,
## autoplay), so those never reach the reports.
##
## Consent: Firebase starts before the ad consent form (Google's order) and Google's consent
## form (UMP, scripts/ads_admob.gd) passes the player's choice to Analytics by itself
## ("consent mode" in AdMob). Nothing in this file has to wait for it.
##
## Backends:
##   - Android release builds made by tools/build_play_aab.sh: the small native plugin
##     tools/android_src/AnalyticsPlugin.java, singleton "RockSkippinAnalytics".
##   - iOS builds with the Godotx Firebase plugin (godot-x/firebase, iOS part only; steps in
##     docs/ios-firebase.md): singletons "GodotxFirebaseCore" and "GodotxFirebaseAnalytics".
##   - Everywhere else (desktop, tests, cloud test APKs): events are only kept in `sent`.

const SINGLETON := "RockSkippinAnalytics"
const IOS_CORE := "GodotxFirebaseCore"
const IOS_ANALYTICS := "GodotxFirebaseAnalytics"
## Google's limits: event and parameter names up to 40 characters, string values up to 100
const MAX_NAME := 40
const MAX_VALUE := 100
## How many events the stub keeps (tests read them)
const KEEP := 200

## Events logged so far in this session, newest last: [name, params] (all backends)
static var sent: Array = []

static var _native: Object = null
static var _ios: Object = null
static var _looked := false


static func _backend() -> Object:
	if not _looked:
		_looked = true
		if Engine.has_singleton(SINGLETON):
			_native = Engine.get_singleton(SINGLETON)
		elif Engine.has_singleton(IOS_ANALYTICS):
			_ios = Engine.get_singleton(IOS_ANALYTICS)
			_start_ios()
	return _native if _native else _ios


## iOS: Firebase is started by the plugin's core, then Analytics. Collection stays on: the
## consent form (UMP) passes an EEA player's choice to Analytics itself, as on Android.
static func _start_ios() -> void:
	if Engine.has_singleton(IOS_CORE):
		var core := Engine.get_singleton(IOS_CORE)
		if core.has_method("initialize"):
			core.call("initialize")
	if _ios.has_method("initialize"):
		_ios.call("initialize")
	if _ios.has_method("set_analytics_collection_enabled"):
		_ios.call("set_analytics_collection_enabled", true)


## True when events go to Firebase (a phone build with the plugin)
static func is_live() -> bool:
	return _backend() != null


## Sends one event. Values are numbers or short strings; bools become 0/1.
static func log_event(event_name: String, params := {}) -> void:
	var clean := {}
	for k in params:
		var v = params[k]
		match typeof(v):
			TYPE_BOOL:
				v = 1 if v else 0
			TYPE_INT, TYPE_FLOAT:
				pass
			_:
				v = String(str(v)).left(MAX_VALUE)
		clean[String(k).left(MAX_NAME)] = v
	var n := event_name.left(MAX_NAME)
	sent.append([n, clean])
	if sent.size() > KEEP:
		sent.pop_front()
	var b := _backend()
	if b == _native and b:
		b.call("logEvent", n, clean)
	elif b:
		b.call("log_event", n, clean)


## Rough score groups, so reports can show how far players get without a long list of scores
static func score_band(s: int) -> String:
	for edge in [100, 250, 500, 1000, 2000, 3000, 5000, 8000]:
		if s < edge:
			return "<%d" % edge
	return "8000+"
