extends Node
## The real time from the internet, for the day guard (scripts/day_guard.gd): one small HTTPS
## request at launch (and when the app comes back after a long time) to a Google address that
## answers with an empty page; only the standard Date header of the answer is read. Nothing about
## the player or the game is sent (no ids, no save data); the request carries what any web request
## does (IP address, a generic engine user agent). TLS is checked against Godot's bundled
## certificates, so a certificate the player installs on the phone cannot fake the answer.
##
## Never in the way: the game does not wait for it. Only a NEW daily reset (gift, free ads,
## missions) waits until it answers, fails or TIMEOUT runs out; offline it fails at once and the
## guard's local rules apply as before.

signal done(ok: bool)

const DayGuardScript := preload("res://scripts/day_guard.gd")

const URL := "https://www.google.com/generate_204"
## Seconds before giving up (slow or flaky network: the local rules apply)
const TIMEOUT := 4.0
## Without a boot clock the answer is used only this long (seconds of app time): app time stops
## while the phone sleeps, so an old answer would run slow
const FRESH_NO_BOOT := 120.0
## Ask again when the app comes back and the last try is older than this (seconds of app time)
const RETRY_AFTER := 3600.0
## Answers before this are not believed (2026-01-01 UTC)
const MIN_UNIX := 1767225600.0

## The address asked; tests may point it elsewhere and go through a proxy with its own CA
var url := URL
var test_proxy_host := ""
var test_proxy_port := 0
var test_tls: TLSOptions = null
var pending := false
## The last answer: real unix time, and the phone's boot clock / app ticks when it arrived
var net_unix := -1.0
var at_boot := -1.0
var at_ticks := -1.0

var _http: HTTPRequest
var _tried_at := -1.0e9


static func _ticks() -> float:
	return Time.get_ticks_msec() / 1000.0


## Starts one request (no-op while one is running)
func check() -> void:
	if pending:
		return
	pending = true
	_tried_at = _ticks()
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	if test_proxy_host != "":
		_http.set_https_proxy(test_proxy_host, test_proxy_port)
	if test_tls != null:
		_http.set_tls_options(test_tls)
	add_child(_http)
	_http.request_completed.connect(_on_completed)
	if _http.request(url, ["Cache-Control: no-cache"], HTTPClient.METHOD_HEAD) != OK:
		_finish(false)
		return
	# A second safety net: whatever happens, the wait ends
	get_tree().create_timer(TIMEOUT + 1.0, true, false, true).timeout.connect(func() -> void:
		if pending:
			_finish(false))


## Asks again when the app came back after a long time (no wait for anything)
func check_if_old() -> void:
	if _ticks() - _tried_at >= RETRY_AFTER:
		check()


func _on_completed(result: int, _code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	if not pending:
		return
	var ok := false
	if result == HTTPRequest.RESULT_SUCCESS:
		for h in headers:
			if h.to_lower().begins_with("date:"):
				var t := parse_http_date(h.substr(5).strip_edges())
				if t >= MIN_UNIX:
					net_unix = t
					at_boot = DayGuardScript.system_boot_s()
					at_ticks = _ticks()
					ok = true
				break
	_finish(ok)



func _finish(ok: bool) -> void:
	pending = false
	if _http != null:
		_http.cancel_request()
		_http.queue_free()
		_http = null
	done.emit(ok)


## The real time now from the last answer, or -1 when there is none usable
func now_estimate(boot_s: float, ticks_s: float) -> float:
	return estimate(net_unix, at_boot, at_ticks, boot_s, ticks_s)


static func estimate(net: float, a_boot: float, a_ticks: float, boot_s: float, ticks_s: float) -> float:
	if net < MIN_UNIX:
		return -1.0
	# Same app run, so the same boot: the boot clock counts sleep too
	if a_boot >= 0.0 and boot_s >= a_boot:
		return net + (boot_s - a_boot)
	if a_ticks >= 0.0 and ticks_s >= a_ticks and ticks_s - a_ticks <= FRESH_NO_BOOT:
		return net + (ticks_s - a_ticks)
	return -1.0


const MONTHS := ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]


## "Wed, 16 Dec 2026 17:22:17 GMT" -> unix seconds (-1 when it does not parse)
static func parse_http_date(s: String) -> float:
	var parts := s.replace(",", " ").split(" ", false)
	if parts.size() < 5:
		return -1.0
	var day := int(parts[1])
	var month := MONTHS.find(parts[2].to_lower().left(3)) + 1
	var year := int(parts[3])
	var hms := parts[4].split(":")
	if month <= 0 or day <= 0 or year < 2000 or hms.size() != 3:
		return -1.0
	return float(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day,
		"hour": int(hms[0]), "minute": int(hms[1]), "second": int(hms[2])}))
