extends RefCounted
## Store ratings and player feedback, kept inside the stores' rules:
## - The automatic ask is ONLY the store's own rating card (Apple's / Google's in-app review),
##   with no question of ours before it (both stores forbid asking "do you like it?" first, and
##   Apple disallows custom review prompts). It may come after a NEW BEST, once the player has
##   played on MIN_DAYS different days and MIN_RUNS runs, at most once per COOLDOWN_DAYS, and never
##   again after the player has used the RATE button. Apple also caps it at 3 a year by itself.
## - The RATE US card is opened by the player from the menu: RATE opens the store's review page
##   (a link, never the in-app card, which may not show), the envelope opens the mail app. No star
##   vote of ours, nothing filtered, nothing rewarded.
## The in-app card needs the "In-app Review" Godot plugin (InappReview node, Android + iOS), which
## is added on the Mac build; until then request_review() only logs (stub).

## Store ids. APP_STORE_ID is known once the iOS app exists in App Store Connect.
const ANDROID_PACKAGE := "com.rockskippin.game"
const APP_STORE_ID := ""
## Where the envelope's mail goes (to be set by the owner before release)
const SUPPORT_EMAIL := "rockskippin.support@gmail.com"

const MIN_DAYS := 3
const MIN_RUNS := 20
const COOLDOWN_DAYS := 90
## Seconds the game over card stays calm before the store card is asked for
const DELAY := 1.5

var runs := 0
var days := 0
var last_day := ""
var last_prompt := 0.0
## The player opened the store from the RATE button: never ask by ourselves again
var rated := false
## A NEW BEST run made the player eligible; the ask waits for a calm moment
var pending := false

var _review: Object = null


func load_from(cf: ConfigFile) -> void:
	runs = int(cf.get_value("rate", "runs", 0))
	days = int(cf.get_value("rate", "days", 0))
	last_day = String(cf.get_value("rate", "last_day", ""))
	last_prompt = float(cf.get_value("rate", "last_prompt", 0.0))
	rated = bool(cf.get_value("rate", "rated", false))


func save_to(cf: ConfigFile) -> void:
	cf.set_value("rate", "runs", runs)
	cf.set_value("rate", "days", days)
	cf.set_value("rate", "last_day", last_day)
	cf.set_value("rate", "last_prompt", last_prompt)
	cf.set_value("rate", "rated", rated)


## One finished run on this calendar day ("YYYY-MM-DD")
func note_run(today: String) -> void:
	runs += 1
	if today != last_day:
		last_day = today
		days += 1


## After a run: should the store's card be asked for at the next calm moment?
func on_run_end(new_best: bool, now: float) -> void:
	if new_best and can_ask(now):
		pending = true


func can_ask(now: float) -> bool:
	if rated or runs < MIN_RUNS or days < MIN_DAYS:
		return false
	return last_prompt <= 0.0 or now - last_prompt >= COOLDOWN_DAYS * 86400.0


## Asks the store for its rating card (shown or not is up to the store). Returns true if asked.
func request_review(tree: SceneTree, now: float) -> bool:
	if not pending:
		return false
	pending = false
	last_prompt = now
	if not ClassDB.class_exists("InappReview"):
		print("[rate] STUB: store rating card would be asked for here")
		return true
	if _review == null:
		_review = ClassDB.instantiate("InappReview")
		tree.root.add_child(_review as Node)
		_review.connect("review_info_generated", func() -> void: _review.call("launch_review_flow"))
	_review.call("generate_review_info")
	return true


## RATE button: the store's write-a-review page for this platform
func store_url() -> String:
	if OS.get_name() == "iOS":
		if APP_STORE_ID == "":
			return ""
		return "https://apps.apple.com/app/id%s?action=write-review" % APP_STORE_ID
	return "https://play.google.com/store/apps/details?id=%s" % ANDROID_PACKAGE


func open_store() -> void:
	rated = true
	pending = false
	var url := store_url()
	if url == "":
		print("[rate] STUB: no App Store id yet")
		return
	# Android: the market:// link opens the Play Store app straight away; the web link is the fallback
	if OS.get_name() == "Android":
		if OS.shell_open("market://details?id=%s" % ANDROID_PACKAGE) == OK:
			return
	OS.shell_open(url)


## Envelope button: the player's mail app with the game version and device filled in
func mail_url(version: String) -> String:
	var subject := "Rock Skippin' feedback"
	var body := "\n\n\n---\nVersion: %s\nDevice: %s (%s %s)" % [version, OS.get_model_name(), OS.get_name(), OS.get_version()]
	return "mailto:%s?subject=%s&body=%s" % [SUPPORT_EMAIL, subject.uri_encode(), body.uri_encode()]


func open_mail(version: String) -> void:
	if SUPPORT_EMAIL == "":
		print("[rate] STUB: no support e-mail yet")
		return
	OS.shell_open(mail_url(version))
