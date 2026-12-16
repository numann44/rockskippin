extends SceneTree
## The daily resets against clock tricks (scripts/day_guard.gd), with the real login gift, free
## diamond ads and daily missions on top. Replays the release audit's trick (date moved back and
## forth to collect the daily gift again) and the honest cases that must keep working.
## Run headless:
##   godot --headless --path . --script res://tests/day_guard_check.gd

const DayGuard := preload("res://scripts/day_guard.gd")
const Diamonds := preload("res://scripts/diamonds.gd")
const Shop := preload("res://scripts/shop.gd")
const Missions := preload("res://scripts/missions.gd")
const NetTime := preload("res://scripts/net_time.gd")

const H := 3600.0
const D := 86400.0
## 2026-12-16 10:00 in Istanbul (UTC+3)
const START := 1797379200.0 + 7.0 * H
const IST := 3.0 * H

var fails := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


## A phone: real time, the clock the player can set, the time since boot, the boot count
class Phone:
	var real := START
	var offset := 0.0
	var bias := IST
	var boot := 5.0 * D
	var boot_n := 40
	var has_boot := true
	var ticks := 0.0
	var app_alive := true
	## The internet time check answered (the real time) at this launch
	var online := false

	func wall() -> float:
		return real + offset

	func wait(s: float) -> void:
		real += s
		boot += s
		ticks += s if app_alive else 0.0

	func restart_phone() -> void:
		boot = 30.0
		boot_n += 1
		app_alive = false

	func open_app() -> void:
		if not app_alive:
			app_alive = true
			ticks = 0.0


## The game on that phone: guard + gift + ads + missions, saved and loaded like the real one
class Game:
	var g := DayGuard.new()
	var dia := Diamonds.new()
	var shop := Shop.new()
	var ms := Missions.new()
	var gifts := 0
	var gift_dia := 0
	var ad_dia := 0
	var refreshes := 0
	var days_seen := {}
	var phone: Phone

	func _init(p: Phone) -> void:
		phone = p
		dia.started = true

	func today() -> String:
		var b: float = phone.boot if phone.has_boot else -1.0
		var n: int = phone.boot_n if phone.has_boot else -1
		var t: float = phone.ticks if phone.app_alive else -1.0
		var d: String
		if phone.online:
			d = g.update(phone.real, phone.bias, b, n, t, true)
		else:
			d = g.update(phone.wall(), phone.bias, b, n, t)
		days_seen[d] = true
		return d

	## Opens the game: gift, missions, then watches every free diamond ad it can
	func visit() -> void:
		var d := today()
		var r := dia.claim_login(d)
		if not r.is_empty():
			gifts += 1
			gift_dia += int(r.get("dia", 0))
		if ms.ensure_day(d, {"throwables": ["stone_classic"], "maps": ["lake_morning"], "met": {"fly": true, "rush": true}}):
			refreshes += 1
		while shop.ads_left(d) > 0:
			shop.use_ad(d)
			ad_dia += Shop.AD_DIA

	## The app is closed and reopened: state goes through a save file
	func reload() -> void:
		var cf := ConfigFile.new()
		g.save_to(cf)
		dia.save_to(cf)
		shop.save_to(cf)
		ms.save_to(cf)
		g = DayGuard.new()
		g.load_from(cf)
		dia = Diamonds.new()
		dia.load_from(cf)
		shop = Shop.new()
		shop.load_from(cf)
		var keep_rng := ms.rng
		ms = Missions.new()
		ms.rng = keep_rng
		ms.load_from(cf)


## Plays honestly for `days`: opens the game a few times a day (morning, evening, 00:30)
func _honest_days(game: Game, phone: Phone, days: int) -> void:
	for i in days:
		for hrs in [3.0, 9.0, 2.0, 10.0]:
			phone.wait(hrs * H)
			game.visit()


func _initialize() -> void:
	_audit_trick()
	_audit_trick_with_restarts_of_the_app()
	_forward_only()
	_restart_loop()
	_no_boot_clock()
	_honest_daily()
	_travel_and_summer_time()
	_wrong_clock_fixed()
	_old_save()
	_online()
	_net_time_parts()
	print("RESULT: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


## The audit: date moved forward a day, gift taken, moved back, forward again ... 34 times in a
## minute, app kept open (as in the audit)
func _audit_trick() -> void:
	var p := Phone.new()
	var game := Game.new(p)
	game.visit()
	var g0 := game.gifts
	var a0 := game.ad_dia
	var r0 := game.refreshes
	for i in 34:
		p.offset = D * (1 + (i % 2))  # +1 day, +2 days, +1 day ...
		p.wait(1.0)
		game.visit()
		p.offset = 0.0
		p.wait(1.0)
		game.visit()
	_ok(game.gifts == g0, "audit trick (back and forth x34): no extra daily gift (%d)" % (game.gifts - g0))
	_ok(game.ad_dia == a0, "audit trick: no extra free diamond ads (%d)" % (game.ad_dia - a0))
	_ok(game.refreshes == r0 and game.ms.swaps_today == 0, "audit trick: missions not refreshed (%d)" % (game.refreshes - r0))
	# The next real day still comes on time
	p.wait(14.0 * H + 60.0)
	game.visit()
	_ok(game.gifts == g0 + 1, "after the trick the next real day's gift comes at midnight")


## Same, but the app is closed and reopened each time (save file round trip)
func _audit_trick_with_restarts_of_the_app() -> void:
	var p := Phone.new()
	var game := Game.new(p)
	game.visit()
	for i in 20:
		p.offset = D * (i + 1)
		p.wait(5.0)
		game.reload()
		game.visit()
		p.offset = 0.0
		p.wait(5.0)
		game.reload()
		game.visit()
	_ok(game.gifts == 1 and game.ad_dia == Shop.AD_PER_DAY, "trick with app restarts: still one gift, %d ad diamonds" % game.ad_dia)


## Date stepped forward a day at a time (never back) with the app kept: the phone's time since
## boot shows only seconds passed
func _forward_only() -> void:
	var p := Phone.new()
	var game := Game.new(p)
	game.visit()
	for i in 30:
		p.offset += D
		p.wait(10.0)
		game.reload()
		game.visit()
	_ok(game.gifts == 1, "forward steps of a day (30x, no phone restart): no extra gift (%d)" % (game.gifts - 1))
	# The player keeps the phone a month ahead: days still come one per real day, the gap
	# closes at 2 h a day (one extra day every 12 days)
	_honest_days(game, p, 24)
	_ok(game.gifts >= 24 and game.gifts <= 28, "then a month ahead for 24 real days: %d gifts (honest 25)" % game.gifts)


## Residual: the phone restarted after every date step. The guard trusts the clock across a
## restart, so a day can be taken early each time; going back pays it back at half speed
func _restart_loop() -> void:
	var p := Phone.new()
	var game := Game.new(p)
	game.visit()
	for i in 10:
		p.offset += D
		p.restart_phone()
		p.wait(60.0)
		p.open_app()
		game.reload()
		game.visit()
	var early := game.gifts - 1
	p.offset = 0.0
	_honest_days(game, p, 30)
	var total := game.gifts
	print("      restart loop: %d days taken early, %d gifts after 30 real days (honest 31)" % [early, total])
	_ok(early == 10, "restart loop (residual): one early day per restart")
	# Restarting the phone does not help the back-and-forth trick
	var q := Phone.new()
	var g2 := Game.new(q)
	g2.visit()
	for i in 10:
		q.offset = D
		q.restart_phone()
		q.wait(60.0)
		q.open_app()
		g2.reload()
		g2.visit()
		q.offset = 0.0
		q.restart_phone()
		q.wait(60.0)
		q.open_app()
		g2.reload()
		g2.visit()
	_ok(g2.gifts == 2, "back and forth with a phone restart each time x10: one early day at most (%d)" % g2.gifts)
	_ok(total <= 32, "restart loop: borrowed days are paid back within 30 days")


## No boot clock (iOS, or Android without it): the clock going back is still never replayed
func _no_boot_clock() -> void:
	var p := Phone.new()
	p.has_boot = false
	var game := Game.new(p)
	game.visit()
	for i in 34:
		p.offset = D
		p.wait(1.0)
		game.visit()
		p.offset = 0.0
		p.wait(1.0)
		game.visit()
	_ok(game.gifts == 2, "no boot clock, back and forth x34: one day taken early at most (%d gifts)" % game.gifts)
	_honest_days(game, p, 10)
	_ok(game.gifts <= 12, "no boot clock: the early day is paid back (%d gifts in 11 days)" % game.gifts)
	# No boot clock, a clock 3 hours ahead fixed while the app was closed: the next day comes at
	# most 3 hours late, once
	var q := Phone.new()
	q.has_boot = false
	q.offset = 3.0 * H
	var g2 := Game.new(q)
	g2.visit()
	q.app_alive = false
	q.wait(H)
	q.offset = 0.0
	q.open_app()
	g2.reload()
	g2.visit()
	_honest_days(g2, q, 7)
	_ok(g2.gifts == 8, "no boot clock, 3 h ahead then fixed: a day each day (%d of 8)" % g2.gifts)


## Honest play: one new day at each local midnight, never two, phone asleep between visits
func _honest_daily() -> void:
	var p := Phone.new()
	var game := Game.new(p)
	game.visit()
	_honest_days(game, p, 30)
	_ok(game.gifts == 31 and game.refreshes == 31, "honest month: 31 gifts, 31 mission days (%d, %d)" % [game.gifts, game.refreshes])
	_ok(game.ad_dia == 31 * Shop.AD_PER_DAY, "honest month: 3 ad diamonds every day (%d)" % game.ad_dia)
	# The day changes at local midnight: 23:59 -> no, 00:01 -> yes
	var p2 := Phone.new()
	var g2 := Game.new(p2)
	g2.visit()
	p2.wait(13.0 * H + 59.0 * 60.0)
	g2.visit()
	_ok(g2.gifts == 1, "23:59 is still the same day")
	p2.wait(2.0 * 60.0)
	g2.visit()
	_ok(g2.gifts == 2, "00:01 is the next day")
	var left := g2.g.seconds_to_next_day(p2.wall(), p2.bias)
	_ok(absf(left - (D - 60.0)) < 2.0, "countdown to the next day: %.0f s" % left)


func _travel_and_summer_time() -> void:
	var p := Phone.new()
	var game := Game.new(p)
	game.visit()
	# Fly west to New York (UTC-5): local date goes back, nothing reopens
	p.wait(15.0 * H)  # 01:00 next day in Istanbul -> new day
	game.visit()
	p.bias = -5.0 * H  # 17:00 the day before in New York
	game.visit()
	_ok(game.gifts == 2, "flying west: the earlier local date does not reopen a day")
	_honest_days(game, p, 5)
	# Dates there: the one already taken in Istanbul, then 4 more in 5 x 24 h from 17:00
	_ok(game.gifts == 6, "5 days in New York: one per new date, none lost (%d)" % game.gifts)
	# Fly east to Tokyo (UTC+9): the new day comes early, once
	p.bias = 9.0 * H
	game.visit()
	_honest_days(game, p, 5)
	_ok(game.gifts >= 12 and game.gifts <= 13, "flying east and 5 days in Tokyo: %d (no lost day, at most one early)" % game.gifts)
	# Summer time: clocks one hour back, then forward
	var g := game.gifts
	p.bias -= H
	game.visit()
	_honest_days(game, p, 3)
	p.bias += H
	game.visit()
	_honest_days(game, p, 3)
	_ok(game.gifts - g == 6, "summer time changes: one day per day (%d)" % (game.gifts - g))
	# Time zone changed back and forth as a trick: one early day at most
	var g3 := game.gifts
	for i in 10:
		p.bias = 14.0 * H
		p.wait(5.0)
		game.visit()
		p.bias = -12.0 * H
		p.wait(5.0)
		game.visit()
	_ok(game.gifts - g3 <= 1, "time zone flipped +14/-12 x10: at most one early day (%d)" % (game.gifts - g3))


func _wrong_clock_fixed() -> void:
	# A year ahead by mistake, fixed by network time without a restart: nothing lost
	var p := Phone.new()
	var game := Game.new(p)
	game.visit()
	p.wait(H)
	p.offset = 365.0 * D
	game.visit()
	p.wait(2.0 * H)
	p.offset = 0.0
	game.visit()
	_honest_days(game, p, 7)
	_ok(game.gifts == 8, "clock a year ahead then fixed (same boot): a day each day (%d of 8)" % game.gifts)
	# Two days ahead, played for 3 days like that, fixed after a phone restart: the 2 days taken
	# early are paid back over the next 4 days, then normal
	var q := Phone.new()
	q.offset = 2.0 * D
	var g2 := Game.new(q)
	g2.visit()
	_honest_days(g2, q, 3)
	q.restart_phone()
	q.wait(H)
	q.open_app()
	q.offset = 0.0
	g2.reload()
	g2.visit()
	var at_fix := g2.gifts
	_honest_days(g2, q, 10)
	print("      2 days ahead fixed after restart: %d gifts in the 10 days after (honest 10)" % (g2.gifts - at_fix))
	_ok(g2.gifts - at_fix >= 8, "clock 2 days ahead fixed after a restart: at most 2 days paid back")
	# A week behind, then fixed forward (network time, no restart): days keep coming, none lost
	var r := Phone.new()
	r.offset = -7.0 * D
	var g3 := Game.new(r)
	g3.visit()
	r.wait(H)
	r.offset = 0.0
	g3.visit()
	_honest_days(g3, r, 10)
	_ok(g3.gifts >= 11, "clock a week behind then fixed: a day each day (%d of 11)" % g3.gifts)


## A save from before the guard; a gift dated in the future (from an earlier clock trick) waits
func _old_save() -> void:
	var p := Phone.new()
	var game := Game.new(p)
	var cf := ConfigFile.new()
	cf.set_value("diamonds", "login_date", "2026-12-20")
	cf.set_value("shop", "ad_date", "2026-12-20")
	cf.set_value("shop", "ad_used", 3)
	game.dia.load_from(cf)
	game.shop.load_from(cf)
	game.g.load_from(cf)
	game.visit()
	_ok(game.gifts == 0 and game.ad_dia == 0, "old save with a gift dated 12-20: nothing on 12-16")
	_honest_days(game, p, 4)
	_ok(game.gifts == 0, "nothing until 12-20 has passed")
	_honest_days(game, p, 1)
	_ok(game.gifts == 1, "12-21: the gift comes again")


## With the internet time: the restart loop gives nothing, honest wrong clocks are fixed at once,
## a flaky network never costs a day
func _online() -> void:
	var p := Phone.new()
	p.online = true
	var game := Game.new(p)
	game.visit()
	for i in 10:
		p.offset += D
		p.restart_phone()
		p.wait(60.0)
		p.open_app()
		game.reload()
		game.visit()
	_ok(game.gifts == 1, "online: date +1 day and phone restart x10: no early day (%d)" % (game.gifts - 1))
	# Offline restart steps borrow; coming online again does not hand anything out until paid back
	var q := Phone.new()
	var g2 := Game.new(q)
	g2.visit()
	for i in 3:
		q.offset += D
		q.restart_phone()
		q.wait(60.0)
		q.open_app()
		g2.reload()
		g2.visit()
	q.online = true
	_honest_days(g2, q, 6)
	_ok(g2.gifts <= 7, "3 days borrowed offline, then online: paid back within 6 days (%d of 7)" % g2.gifts)
	# A week behind, online: the right day at once
	var r := Phone.new()
	r.offset = -7.0 * D
	var g3 := Game.new(r)
	g3.visit()
	r.wait(H)
	r.online = true
	g3.visit()
	_ok(g3.g.day == DayGuard.date_of(r.real + r.bias), "clock a week behind, online: today's real date at once (%s)" % g3.g.day)
	# Honest phone 3 h fast, network on and off at random: one day per day, none lost
	var f := Phone.new()
	f.offset = 3.0 * H
	var g4 := Game.new(f)
	g4.visit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 20:
		for hrs in [3.0, 9.0, 2.0, 10.0]:
			f.wait(hrs * H)
			f.online = rng.randf() < 0.5
			g4.visit()
	_ok(g4.gifts >= 20 and g4.gifts <= 22, "phone 3 h fast, flaky network, 20 days: %d gifts (21 honest)" % g4.gifts)


func _net_time_parts() -> void:
	var t := NetTime.parse_http_date("Wed, 16 Dec 2026 17:22:17 GMT")
	_ok(t == 1797379200.0 + 17.0 * H + 22.0 * 60.0 + 17.0, "Date header parsed (%.0f)" % t)
	_ok(NetTime.parse_http_date("garbage") < 0.0, "a broken Date header is ignored")
	_ok(NetTime.estimate(START, 100.0, 5.0, 400.0, 30.0) == START + 300.0, "answer moves on with the boot clock")
	_ok(NetTime.estimate(START, -1.0, 5.0, -1.0, 65.0) == START + 60.0, "no boot clock: fresh answer moves on with app time")
	_ok(NetTime.estimate(START, -1.0, 5.0, -1.0, 500.0) < 0.0, "no boot clock: an old answer is not used")
	_ok(NetTime.estimate(1000.0, 1.0, 1.0, 2.0, 2.0) < 0.0, "an absurd time is not used")
