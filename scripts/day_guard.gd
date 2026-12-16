extends RefCounted
## The one clock behind everything that resets "once a day": the daily gift, the free diamond ads'
## daily limit, the daily missions and their swaps, the interstitial daily cap.
##
## The game has no server, so the phone's clock is the only date it gets, and a player can move it.
## Moving it back and forth must never hand out a day's rewards again, while an honest player
## (time zones, travel, summer time, a wrong clock that gets corrected) must not lose anything.
##
## How: the guard keeps its own clock, `trusted`, saved with the game. It never runs backwards.
## - It moves on by the real time that passed: on Android the phone's time since boot
##   (SystemClock.elapsedRealtime, counts sleep too, cannot be set by the player) while the phone
##   was not restarted; otherwise by how far the phone's clock went past the latest time it ever
##   showed (so back and then forward again counts nothing).
## - When the phone's clock is ahead of `trusted` and the guard cannot tell why (it was moved
##   forward without a restart), `trusted` closes that gap slowly: at most CATCH_UP of the real
##   time that passes (2 h a day). A forward jump gains nothing right away.
## - When the phone's clock is behind `trusted` (it was moved back, or a clock that was ahead got
##   corrected), `trusted` keeps going at AHEAD_RATE (half speed) until they meet. Days taken
##   early are paid back that way; nothing is handed out twice.
## - When the real time is known from the internet (scripts/net_time.gd), it is used instead of
##   the phone's clock and believed: `trusted` jumps up to it if behind (never down).
## The day is the local date of `trusted` (current time zone, summer time included) and it only
## ever moves forward: flying west or changing the time zone back never opens a day again.
##
## Pure logic: update() takes all its inputs, so tests can replay any clock story.

const SECTION := "clock"

## Speed of `trusted` while the phone's clock is behind it (1.0 = real time)
const AHEAD_RATE := 0.5
## While the phone's clock is ahead (moved forward with no restart), `trusted` gains at most this
## share of the real time on top (1/12 = 2 hours a day)
const CATCH_UP := 1.0 / 12.0
## Gaps under this (seconds) are the phone's normal clock fixes: `trusted` just follows the phone
const SNAP := 300.0

# ------------------------------------------------------------------ state (saved)

## The guard's own clock (unix seconds); 0 = never started
var trusted := 0.0
## The phone's clock at the last check, and the latest it ever showed
var last_wall := 0.0
var high_wall := 0.0
## Seconds since the phone booted at the last check (-1 = not known) and that boot's number
var last_boot := -1.0
var last_boot_n := -1
## The last day handed out ("YYYY-MM-DD")
var day := ""

## This app process: ticks (seconds) at the last check, -1 before the first one (not saved)
var _last_ticks := -1.0


## Moves the guard on and returns the day. wall: the phone's unix time; bias: the current time
## zone offset in seconds (summer time included); boot_s: seconds since boot (-1 = unknown);
## boot_n: the phone's boot count (-1 = unknown); ticks_s: seconds since this app started;
## verified: `wall` is the real time from the internet, not the phone's clock.
func update(wall: float, bias: float, boot_s: float = -1.0, boot_n: int = -1, ticks_s: float = -1.0, verified := false) -> String:
	if trusted <= 0.0:
		trusted = wall
		high_wall = wall
	else:
		var real := _elapsed(wall, boot_s, boot_n, ticks_s)
		var t := trusted + real
		var gap := wall - t
		if absf(gap) <= SNAP or (verified and gap > 0.0):
			t = maxf(t, wall)
		elif gap > 0.0:
			t += minf(gap - SNAP, real * CATCH_UP)
		else:
			t -= minf(-gap - SNAP, real * (1.0 - AHEAD_RATE))
		trusted = maxf(trusted, t)
	last_wall = wall
	high_wall = maxf(high_wall, wall)
	last_boot = boot_s
	last_boot_n = boot_n
	_last_ticks = ticks_s
	var d := date_of(trusted + bias)
	if d > day:
		day = d
	return day


## Real seconds since the last check, as well as the guard can know them
func _elapsed(wall: float, boot_s: float, boot_n: int, ticks_s: float) -> float:
	# The phone's clock counts only where it passes the latest time it ever showed: moving it back
	# and then forward again is not time passing
	var wall_d := maxf(0.0, wall - maxf(high_wall, last_wall))
	if boot_s >= 0.0 and last_boot >= 0.0:
		var same: bool
		if boot_n >= 0 and last_boot_n >= 0:
			same = boot_n == last_boot_n
		else:
			# No boot count: the boot began before the last check (in the phone's own clock), so it
			# is the same boot; a boot that began after it is a restart
			same = boot_s >= last_boot and wall - boot_s < last_wall + SNAP
		if same and boot_s >= last_boot:
			return boot_s - last_boot
		# Restarted: at least the time since boot passed; the phone's clock may say more (it was off)
		return maxf(wall_d, boot_s)
	if ticks_s >= 0.0 and _last_ticks >= 0.0 and ticks_s >= _last_ticks:
		# Same app run, no boot clock: at least the app's own time passed (it does not count sleep)
		return maxf(wall_d, ticks_s - _last_ticks)
	return wall_d


## Seconds (by the phone's clock) until the next day begins, for the "NEW GOALS IN" style clocks.
## Mostly the time to local midnight; longer while the guard is paying back days taken early.
func seconds_to_next_day(wall: float, bias: float) -> float:
	var next := Time.get_unix_time_from_datetime_string(day + "T00:00:00") + 86400.0
	var left := maxf(0.0, next - (trusted + bias))
	var gap := wall - trusted
	if gap < -SNAP:
		# Behind: trusted runs at AHEAD_RATE until it meets the phone's clock, then at full speed
		var meet := -gap / (1.0 - AHEAD_RATE)
		var by_meet := meet * AHEAD_RATE
		return left / AHEAD_RATE if left <= by_meet else meet + (left - by_meet)
	if gap > SNAP:
		return left / (1.0 + CATCH_UP)
	return left


static func date_of(local_unix: float) -> String:
	return Time.get_date_string_from_unix_time(int(floor(local_unix)))


# ------------------------------------------------------------------ the phone's clocks

## The current time zone offset in seconds, summer time included (local clock minus UTC)
static func system_bias() -> float:
	var now := Time.get_unix_time_from_system()
	var local := Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system())
	# Round to whole minutes (the two reads can fall on either side of a second)
	return round((float(local) - floor(now)) / 60.0) * 60.0


static var _sc = null
static var _boot_n := -2


## Seconds since the phone booted, sleep included (Android); -1 where it is not known
static func system_boot_s() -> float:
	if OS.get_name() != "Android":
		return -1.0
	if _sc == null:
		_sc = JavaClassWrapper.wrap("android.os.SystemClock")
	if _sc == null:
		return -1.0
	var ms = _sc.elapsedRealtime()
	return float(ms) / 1000.0 if ms is int or ms is float else -1.0


## The phone's boot count (Android 7+, fixed while the app runs); -1 where it is not known
static func system_boot_n() -> int:
	if _boot_n != -2:
		return _boot_n
	_boot_n = -1
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var act = Engine.get_singleton("AndroidRuntime").getActivity()
		var g = JavaClassWrapper.wrap("android.provider.Settings$Global")
		if act != null and g != null:
			var n = g.getInt(act.getContentResolver(), "boot_count", -1)
			if n is int:
				_boot_n = n
	return _boot_n


## update() with the phone's own clocks; net_wall: the real time from the internet (-1 = none)
func update_now(net_wall: float = -1.0) -> String:
	var verified := net_wall > 0.0
	return update(net_wall if verified else Time.get_unix_time_from_system(), system_bias(),
		system_boot_s(), system_boot_n(), Time.get_ticks_msec() / 1000.0, verified)


func seconds_to_next_day_now() -> float:
	return seconds_to_next_day(Time.get_unix_time_from_system(), system_bias())


# ------------------------------------------------------------------ save

func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "trusted", trusted)
	cf.set_value(SECTION, "last_wall", last_wall)
	cf.set_value(SECTION, "high_wall", high_wall)
	cf.set_value(SECTION, "last_boot", last_boot)
	cf.set_value(SECTION, "last_boot_n", last_boot_n)
	cf.set_value(SECTION, "day", day)


func load_from(cf: ConfigFile) -> void:
	trusted = float(cf.get_value(SECTION, "trusted", 0.0))
	last_wall = float(cf.get_value(SECTION, "last_wall", 0.0))
	high_wall = float(cf.get_value(SECTION, "high_wall", last_wall))
	last_boot = float(cf.get_value(SECTION, "last_boot", -1.0))
	last_boot_n = int(cf.get_value(SECTION, "last_boot_n", -1))
	day = String(cf.get_value(SECTION, "day", ""))
