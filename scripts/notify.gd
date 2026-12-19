extends RefCounted
## Local notifications: every reminder the game plans goes through here (what and when:
## scripts/reminders.gd). Nothing leaves the phone: the phone itself shows them at their time.
##
## Two backends:
##   - the Notification Scheduler plugin (godot-mobile-plugins/godot-notification-scheduler, MIT,
##     one plugin for Android and iOS, singleton "NotificationSchedulerPlugin") on a phone build
##     that has it compiled in (Android: gradle build; iOS: Xcode export). It keeps planned
##     notifications across a phone restart.
##   - STUB everywhere else (desktop, tests, the cloud test APKs): nothing is shown; what would be
##     planned is kept in `stub_planned` and printed, so tests can read it.
##
## Android: the small status bar icon is the drawable "ic_stat_skip" (android/build/res); the
## channel "reminders" is made on start. iOS uses the app icon.
## Command line (stub only): --notify-denied makes the permission answer "no".

const SINGLETON := "NotificationSchedulerPlugin"
const CHANNEL := "reminders"
const SMALL_ICON := "ic_stat_skip"

static var _plugin: Object = null
static var _started := false
## Called with true / false when the player answers the permission question
static var _on_answer: Callable
## STUB: what is planned now ({"id", "delay", "title", "body"}), and the fake permission
static var stub_planned: Array = []
static var stub_permission := false


static func start() -> void:
	if _started:
		return
	_started = true
	if Engine.has_singleton(SINGLETON):
		_plugin = Engine.get_singleton(SINGLETON)
		_plugin.connect("post_notifications_permission_granted", func(_p: String) -> void: _answer(true))
		_plugin.connect("post_notifications_permission_denied", func(_p: String) -> void: _answer(false))
		_plugin.initialize()
		# Android only (iOS has no channels)
		if _plugin.has_method("create_notification_channel"):
			_plugin.create_notification_channel({
				"channel_id": CHANNEL, "channel_name": Loc.t("Reminders"),
				"channel_description": Loc.t("Daily gift and mission reminders"),
				"channel_importance": 3, "badge_enabled": false})
	else:
		print("[notify] STUB (no notification plugin in this build)")


## Drops the answer callback (it points at the game scene; see Store.detach)
static func detach() -> void:
	_on_answer = Callable()


static func is_live() -> bool:
	return _plugin != null


static func has_permission() -> bool:
	if _plugin:
		return bool(_plugin.has_post_notifications_permission())
	return stub_permission


## Shows the phone's own permission question; answer(granted) is called when the player answered
## (at once when the phone needs no question, e.g. Android 12 and older)
static func ask_permission(answer: Callable) -> void:
	_on_answer = answer
	if _plugin:
		if bool(_plugin.has_post_notifications_permission()):
			_answer(true)
		else:
			_plugin.request_post_notifications_permission()
		return
	print("[notify] STUB permission question")
	_answer(not ("--notify-denied" in OS.get_cmdline_user_args()))


static func _answer(granted: bool) -> void:
	if not _plugin:
		stub_permission = granted
	var cb := _on_answer
	_on_answer = Callable()
	if cb.is_valid():
		cb.call(granted)


## Opens the phone's settings page of the game (to switch notifications on after a "no")
static func open_settings() -> void:
	if _plugin:
		_plugin.open_app_info_settings()
	else:
		print("[notify] STUB open app settings")


## Plans one notification `delay` seconds from now
static func schedule(id: int, delay: int, title: String, body: String) -> void:
	if _plugin:
		_plugin.schedule({"notification_id": id, "channel_id": CHANNEL, "title": title,
			"content": body, "small_icon_name": SMALL_ICON, "delay": maxi(1, delay)})
		return
	stub_planned.append({"id": id, "delay": delay, "title": title, "body": body})
	print("[notify] STUB #%d in %.1f h: %s / %s" % [id, delay / 3600.0, title, body])


static func cancel(ids: Array) -> void:
	for id in ids:
		if _plugin:
			_plugin.cancel(int(id))
		else:
			stub_planned = stub_planned.filter(func(p: Dictionary) -> bool: return int(p["id"]) != int(id))
