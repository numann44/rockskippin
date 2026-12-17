extends SceneTree
## Reminder notifications (scripts/reminders.gd + the stub of scripts/notify.gd): the schedule
## (2 a day for 3 days, evenings to day 7, then quiet), quiet hours, the game's own day, true-only
## lines, no repeats, the permission rule and the save.
## Run headless:
##   godot --headless --path . --script res://tests/reminders_check.gd

const Reminders := preload("res://scripts/reminders.gd")
const Notify := preload("res://scripts/notify.gd")

const H := 3600.0
const D := 86400.0
## 2026-12-17 00:00 UTC, and Istanbul (UTC+3)
const DAY0 := 1797465600.0
const IST := 3.0 * H

var fails := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


## Local hour (0-24, fractional) of a phone time in Istanbul
func _lh(t: float, bias := IST) -> float:
	return fposmod((t + bias) / H, 24.0)


## A snapshot as main fills it: the player closes the game at local hour `h` today
func _snap(h: float, extra := {}) -> Dictionary:
	var now := DAY0 - IST + h * H
	var s := {"now": now, "bias": IST, "to_next": (24.0 - h) * H, "gift_day": 3, "gift_dia": 0,
		"unlock": "", "best": 4250, "best_text": "4,250", "last_map": "Swamp", "diamonds": true}
	s.merge(extra, true)
	return s


func _init() -> void:
	# --- the schedule
	var r = Reminders.new()
	var s := _snap(20.0)
	var p: Array = r.plan(s)
	_ok(p.size() == 10, "10 lines planned in all (got %d)" % p.size())
	var per_day := {}
	var last_at := 0.0
	var quiet_ok := true
	var sorted := true
	for n in p:
		var day := int(floor((float(n["at"]) + IST) / D)) - int(floor((s["now"] + IST) / D))
		per_day[day] = int(per_day.get(day, 0)) + 1
		var lh := _lh(float(n["at"]))
		if lh >= 22.0 or lh < 10.0:
			quiet_ok = false
		if float(n["at"]) < last_at:
			sorted = false
		last_at = float(n["at"])
	_ok(not per_day.has(0), "nothing more on the day the player played")
	_ok(per_day.get(1, 0) == 2 and per_day.get(2, 0) == 2 and per_day.get(3, 0) == 2, "days 1-3: morning + evening")
	_ok(per_day.get(4, 0) == 1 and per_day.get(7, 0) == 1, "days 4-7: evening only")
	_ok(not per_day.has(8), "quiet after day 7")
	_ok(quiet_ok, "never between 22:00 and 10:00")
	_ok(sorted, "soonest first")
	_ok(absf(_lh(float(p[0]["at"])) - 10.5) < 0.01, "morning at 10:30 local")
	_ok(absf(_lh(float(p[1]["at"])) - 19.0) < 0.01, "evening at 19:00 by default")
	_ok(String(p[9]["theme"]) == "comeback" and String(p[9]["title"]) == "Swamp misses you", "day 7 evening: comeback with the last map")

	# --- no line twice in a row, no theme twice in a row
	var rep_ok := true
	for i in range(1, p.size()):
		if String(p[i]["title"]) == String(p[i - 1]["title"]) or String(p[i]["theme"]) == String(p[i - 1]["theme"]):
			rep_ok = false
	_ok(rep_ok, "no line or theme twice in a row")
	var themes := {}
	for n in p:
		themes[String(n["theme"])] = true
	_ok(themes.size() >= 5, "a varied mix (%d themes)" % themes.size())
	var filled := true
	for n in p:
		if "{" in String(n["title"]) + String(n["body"]):
			filled = false
	_ok(filled, "every placeholder filled")

	# --- true-only lines
	var r2 = Reminders.new()
	var p2: Array = r2.plan(_snap(20.0, {"best": 0, "diamonds": false, "unlock": ""}))
	var bad := false
	for n in p2:
		if String(n["theme"]) in ["best", "diamonds", "unlock", "gift7"]:
			bad = true
	_ok(not bad, "no best/diamonds/unlock/day-7 line when not true")
	var r3 = Reminders.new()
	var p3: Array = r3.plan(_snap(20.0, {"unlock": "Swamp"}))
	_ok(String(p3[1]["theme"]) == "unlock" and String(p3[1]["title"]) == "Swamp is yours to unlock", "first evening: the unlock line when the gold covers one")
	var r4 = Reminders.new()
	var p4: Array = r4.plan(_snap(20.0, {"gift_day": 7, "gift_dia": 10}))
	_ok(String(p4[0]["theme"]) == "gift7", "first morning: the day 7 gift when it is next")

	# --- the game's own day starts late (phone clock was ahead): nothing before it, quiet kept
	var r5 = Reminders.new()
	var p5: Array = r5.plan(_snap(20.0, {"to_next": 4.0 * H + 11.0 * H}))
	var start5: float = _snap(20.0)["now"] + 15.0 * H
	_ok(float(p5[0]["at"]) >= start5, "never before the game's next day begins")
	var q5 := true
	for n in p5:
		var lh := _lh(float(n["at"]))
		if lh >= 22.0 or lh < 10.0:
			q5 = false
	_ok(q5, "late day start still keeps the quiet hours")

	# --- usual hour: median of launches, kept in 17-21
	var r6 = Reminders.new()
	for h in [8, 8, 9, 8, 7]:
		r6.note_open(h)
	_ok(r6.evening_hour() == 17, "morning player: evening clamped to 17:00")
	var r7 = Reminders.new()
	for h in [22, 23, 22, 20, 23]:
		r7.note_open(h)
	_ok(r7.evening_hour() == 21, "night player: evening clamped to 21:00")
	var r8 = Reminders.new()
	for h in [18, 18, 19, 18]:
		r8.note_open(h)
	_ok(r8.evening_hour() == 18, "evening player: 18:00")

	# --- shown lines are remembered: the next plan starts with something else
	var r9 = Reminders.new()
	var a: Array = r9.plan(_snap(20.0))
	var ids: Array = r9.settle(float(a[0]["at"]) + 60.0)
	_ok(ids.size() == 10 and r9.planned.is_empty(), "opening cancels all 10")
	_ok(r9.last_line == "%s:%d" % [a[0]["theme"], a[0]["line"]], "the shown line is remembered")
	var b: Array = r9.plan(_snap(12.0))
	_ok(String(b[0]["title"]) != String(a[0]["title"]), "next plan does not repeat the last shown line")

	# --- permission rule
	var r10 = Reminders.new()
	r10.gift_claims = 1
	_ok(not r10.should_ask(), "no question after the first gift")
	r10.gift_claims = 2
	_ok(r10.should_ask(), "question after the second gift")
	r10.asked = true
	_ok(not r10.should_ask(), "never asked twice")
	r10.asked = false
	r10.enabled = false
	_ok(not r10.should_ask(), "not asked when switched off")

	# --- save
	var cf := ConfigFile.new()
	r9.gift_claims = 4
	r9.asked = true
	r9.enabled = false
	r9.note_open(18)
	r9.save_to(cf)
	var r11 = Reminders.new()
	r11.load_from(cf)
	_ok(r11.gift_claims == 4 and r11.asked and not r11.enabled and r11.hours == r9.hours \
		and r11.planned.size() == r9.planned.size() and r11.next_line == r9.next_line, "save and load keep everything")

	# --- notify stub
	Notify.start()
	_ok(not Notify.is_live(), "stub in a build without the plugin")
	for n in a:
		Notify.schedule(int(n["id"]), 100, String(n["title"]), String(n["body"]))
	_ok(Notify.stub_planned.size() == 10, "stub keeps what is planned")
	Notify.cancel(range(1, 11))
	_ok(Notify.stub_planned.is_empty(), "cancel clears it")
	var answered := [false]
	Notify.ask_permission(func(g: bool) -> void: answered[0] = g)
	_ok(answered[0] and Notify.has_permission(), "stub permission answer")
	Notify.detach()

	print("\n%s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILURES", fails])
	quit(1 if fails > 0 else 0)
