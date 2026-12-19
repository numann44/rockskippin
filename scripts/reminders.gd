extends RefCounted
## Reminder notifications: WHAT to send and WHEN (the sending itself is scripts/notify.gd).
##
## Rules (approved 2026-12-17):
##   - local notifications only, planned on the phone; nothing leaves the device
##   - planned again every time the game goes to the background or closes, all cancelled when it
##     opens: whoever played today hears nothing more today, the plan starts tomorrow
##   - away days 1-3: a MORNING (10:30) and an EVENING line; days 4-7: EVENING only; day 7's
##     evening is the comeback line; after that nothing (at most 10 in all)
##   - EVENING = the hour the player usually opens the game, kept within 17:00-21:00 (19:00 at
##     first); never anything between 22:00 and 10:00
##   - the days follow the game's own protected clock (scripts/day_guard.gd): a line about today's
##     gift never arrives before that gift really unlocks
##   - each line is only sent when it is true then; the same line never comes twice in a row and
##     the same theme not in two slots in a row when another true theme exists
##   - permission is asked once, right after the second daily gift is collected; a "no" is never
##     asked again (the SETTINGS switch then opens the phone's app settings)

const SECTION := "notify"

## Morning slot (local time) and the evening window
const MORNING := Vector2i(10, 30)
const EVENING_DEFAULT := 19
const EVENING_MIN := 17
const EVENING_MAX := 21
## Nothing is ever planned in [QUIET_FROM, 24) or [0, QUIET_TO)
const QUIET_FROM := 22
const QUIET_TO := 10
## Days away that get a morning line too, and the last day (comeback) after which all is quiet
const BOTH_SLOTS_DAYS := 3
const LAST_DAY := 7
## Launch hours kept to find the player's usual hour
const HOURS_KEPT := 14
## Gift claims after which the permission is asked
const ASK_AFTER_CLAIMS := 2

## The lines, by theme. {n} gift day, {map} map name, {best} best score (formatted by main).
const LINES := {
	"gift": [
		["Your daily gift is here", "Come skip and collect it."],
		["Day {n} gift is waiting", "It's sitting right on the shore."],
		["Don't forget your gift!", "Today's reward is ready."],
		["Psst... free gift", "Tap in before it gets lonely."],
		["A gift washed ashore", "It has your name on it."],
		["Gift day {n} unlocked", "One tap and it's yours."],
	],
	"gift7": [
		["Day 7: diamonds!", "The big gift is on the shore."],
		["It's the big one today", "{dia} diamonds are waiting."],
		["Week complete!", "Your diamond gift is ready."],
	],
	"diamonds": [
		["Free diamonds today", "They're waiting in the SHOP."],
		["Shiny things ahead", "Collect today's free diamonds."],
		["Diamonds, anyone?", "Grab today's free ones."],
		["Your diamonds miss you", "Come pick them up."],
	],
	"missions": [
		["New missions are in", "Fresh goals for today."],
		["Today's goals are here", "Gold is waiting for you."],
		["Fresh missions!", "Pick one and go skip."],
		["New day, new missions", "Let's see what you've got."],
	],
	"noskip": [
		["No skips today?", "The water's still waiting."],
		["Didn't skip today?", "One quick run before bed."],
		["Your stone is bored", "Give it a throw."],
		["The lake is too quiet", "Come make some ripples."],
		["Just one run?", "Your stone says yes."],
		["Skip o'clock!", "Perfect time for a throw."],
	],
	"open_missions": [
		["Missions still open", "One good run could do it."],
		["So close to your goals", "Finish today's missions."],
		["Gold left on the table", "Today's missions are waiting."],
	],
	"unlock": [
		["{map} is yours to unlock", "You have the gold. Go skip there."],
		["You can afford something new", "Check what's waiting."],
		["Enough gold for {map}!", "Time to try it out."],
	],
	"best": [
		["Your best is {best}", "Think you can beat it?"],
		["{best} to beat", "Today feels lucky."],
		["New record tonight?", "Only one way to find out."],
	],
	"comeback": [
		["{last} misses you", "The water's calm. Perfect for skipping."],
		["Long time no skip!", "Your stones are waiting."],
		["We saved your spot", "Come back for a throw."],
	],
}

## Which themes may fill each slot, in order of preference (the first true one that is not the
## previous slot's theme wins; the order rotates a little per day so the mix stays varied)
const MORNING_THEMES := ["gift", "missions", "diamonds"]
const EVENING_THEMES := ["noskip", "unlock", "open_missions", "best", "gift"]

## The player's SETTINGS switch (on by default; nothing is sent without the phone's permission)
var enabled := true
## The system permission question was asked (never asked again)
var asked := false
## Daily gifts collected so far (the question comes after the second)
var gift_claims := 0
## Local hours the game was opened at, newest last
var hours: Array = []
## Last delivered theme and line ("theme:index"), and per theme the next line to use
var last_theme := ""
var last_line := ""
var next_line: Dictionary = {}
## What is planned now: [{"id", "at", "theme", "line"}] (moved into last_* once its time passed)
var planned: Array = []


## The evening hour: the median of recent launch hours, kept in the evening window
func evening_hour() -> int:
	if hours.is_empty():
		return EVENING_DEFAULT
	var s := hours.duplicate()
	s.sort()
	return clampi(int(s[s.size() / 2]), EVENING_MIN, EVENING_MAX)


## The game was opened (launch or back from the background) at this local hour
func note_open(local_hour: int) -> void:
	hours.append(local_hour)
	while hours.size() > HOURS_KEPT:
		hours.pop_front()


## Lines whose time has passed were shown: each theme's turn moves on, and the last one is
## remembered so the next plan does not repeat it. Returns the ids that were planned (all of them
## are cancelled on open).
func settle(now: float) -> Array:
	var ids := []
	var shown := []
	for p in planned:
		ids.append(int(p["id"]))
		if float(p["at"]) <= now:
			shown.append(p)
	shown.sort_custom(func(a, b) -> bool: return float(a["at"]) < float(b["at"]))
	for p in shown:
		var theme := String(p["theme"])
		var li := int(p["line"])
		last_theme = theme
		last_line = "%s:%d" % [theme, li]
		next_line[theme] = (li + 1) % (LINES.get(theme, [[]]) as Array).size()
	planned = []
	return ids


## True once the gift count says it is time for the one permission question
func should_ask() -> bool:
	return enabled and not asked and gift_claims >= ASK_AFTER_CLAIMS


## Plans the next days. s (a snapshot main fills in):
##   now        phone clock (unix, UTC)
##   bias       local offset in seconds (day_guard.system_bias)
##   to_next    seconds until the game's own next day begins (day_guard)
##   gift_day   the next daily gift's day (1..7) and gift_dia its diamonds when day 7
##   unlock     name of a locked map or stone the gold already covers ("" if none)
##   best       best score (0 = none yet), best_text the same written for the player
##   last_map   name of the map played last
##   diamonds   true when free SHOP diamonds exist in this build (rewarded ads)
## Returns [{"id", "at", "title", "body", "theme", "line"}], soonest first, and keeps it in
## `planned`.
func plan(s: Dictionary) -> Array:
	planned = []
	var out := []
	var now := float(s["now"])
	var bias := float(s.get("bias", 0.0))
	var start := now + maxf(0.0, float(s.get("to_next", 0.0)))
	var prev_theme := last_theme
	var prev_line := last_line
	var used: Dictionary = next_line.duplicate()
	var counts := {}
	var id := 1
	for k in range(1, LAST_DAY + 1):
		# The k-th day after today begins (game clock) at day_start, in phone time
		var day_start := start + (k - 1) * 86400.0
		var slots := []
		if k <= BOTH_SLOTS_DAYS:
			slots.append("morning")
		slots.append("evening")
		for slot in slots:
			var at := _slot_time(day_start, bias, slot)
			if at < 0.0:
				continue
			var theme := _pick_theme(slot, k, s, prev_theme, counts)
			if theme == "":
				continue
			counts[theme] = int(counts.get(theme, 0)) + 1
			var li := _pick_line(theme, used, prev_line)
			var line: Array = LINES[theme][li]
			out.append({"id": id, "at": at, "theme": theme, "line": li,
				"title": _fill(String(line[0]), s), "body": _fill(String(line[1]), s)})
			planned.append({"id": id, "at": at, "theme": theme, "line": li})
			id += 1
			prev_theme = theme
			prev_line = "%s:%d" % [theme, li]
	return out


## When a slot of the day that starts at day_start fires (phone time), or -1 when it would land in
## the quiet hours (the game's day began too late for it)
func _slot_time(day_start: float, bias: float, slot: String) -> float:
	# Local midnight of that day (an hour in, so a day that begins exactly at midnight is that day)
	var local := day_start + bias + 3600.0
	var midnight := floorf(local / 86400.0) * 86400.0 - bias
	var h := float(MORNING.x) + MORNING.y / 60.0 if slot == "morning" else float(evening_hour())
	var at := maxf(midnight + h * 3600.0, day_start)
	var lh := fposmod((at + bias) / 3600.0, 24.0)
	if lh >= QUIET_FROM or lh < QUIET_TO:
		return -1.0
	return at


## The theme for one slot: day 7's evening is the comeback, day 1's morning the day-7 gift when it
## is next; otherwise the least used true theme (see below)
func _pick_theme(slot: String, k: int, s: Dictionary, prev: String, counts: Dictionary) -> String:
	if slot == "evening" and k == LAST_DAY:
		return "comeback"
	if slot == "morning" and k == 1 and int(s.get("gift_day", 1)) == 7:
		return "gift7"
	var themes: Array = (MORNING_THEMES if slot == "morning" else EVENING_THEMES).duplicate()
	var true_ones := []
	for t in themes:
		if _true(t, s):
			true_ones.append(t)
	if true_ones.is_empty():
		return ""
	# The unlock line is the most useful evening line: first on the first evening
	if slot == "evening" and k == 1 and "unlock" in true_ones:
		if prev != "unlock":
			return "unlock"
	# The least used theme of this plan so far, in a per-day rotation, never the previous one
	var r := (k - 1) % true_ones.size()
	var best := ""
	for i in true_ones.size():
		var t: String = true_ones[(r + i) % true_ones.size()]
		if t == prev and true_ones.size() > 1:
			continue
		if best == "" or int(counts.get(t, 0)) < int(counts.get(best, 0)):
			best = t
	return best


## True when the theme says something true on a day the player has not opened the game
func _true(theme: String, s: Dictionary) -> bool:
	match theme:
		"diamonds":
			return bool(s.get("diamonds", false))
		"unlock":
			return String(s.get("unlock", "")) != ""
		"best":
			return int(s.get("best", 0)) > 0
		"gift7":
			return int(s.get("gift_day", 1)) == 7
	# Gift, missions (new and still open), "no skips today" are true on every day away
	return true


## The next line of a theme in turn, skipping the one just sent
func _pick_line(theme: String, used: Dictionary, prev_line: String) -> int:
	var n: int = (LINES[theme] as Array).size()
	var i := int(used.get(theme, 0)) % n
	if "%s:%d" % [theme, i] == prev_line and n > 1:
		i = (i + 1) % n
	used[theme] = (i + 1) % n
	return i


static func _fill(t: String, s: Dictionary) -> String:
	return Loc.t(t).replace("{n}", str(s.get("gift_day", 1))) \
		.replace("{dia}", str(s.get("gift_dia", 10))) \
		.replace("{map}", Loc.t(String(s.get("unlock", "")))) \
		.replace("{best}", String(s.get("best_text", str(s.get("best", 0))))) \
		.replace("{last}", Loc.t(String(s.get("last_map", "The lake"))))


func save_to(cf: ConfigFile) -> void:
	cf.set_value(SECTION, "enabled", enabled)
	cf.set_value(SECTION, "asked", asked)
	cf.set_value(SECTION, "gift_claims", gift_claims)
	cf.set_value(SECTION, "hours", hours)
	cf.set_value(SECTION, "last_theme", last_theme)
	cf.set_value(SECTION, "last_line", last_line)
	cf.set_value(SECTION, "next_line", next_line)
	cf.set_value(SECTION, "planned", planned)


func load_from(cf: ConfigFile) -> void:
	enabled = bool(cf.get_value(SECTION, "enabled", true))
	asked = bool(cf.get_value(SECTION, "asked", false))
	gift_claims = int(cf.get_value(SECTION, "gift_claims", 0))
	hours = Array(cf.get_value(SECTION, "hours", []))
	last_theme = String(cf.get_value(SECTION, "last_theme", ""))
	last_line = String(cf.get_value(SECTION, "last_line", ""))
	next_line = Dictionary(cf.get_value(SECTION, "next_line", {}))
	planned = Array(cf.get_value(SECTION, "planned", []))
