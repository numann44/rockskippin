extends SceneTree
## Ads and purchases: the interstitial rules (scripts/ad_rules.gd), purchase delivery once per
## token (scripts/shop.gd grant), then the game itself with a throwaway save and the STUB
## backends: an interstitial on leaving every 3rd game over card and never on a NEW BEST, with NO
## ADS or right after a rewarded ad; a stub purchase delivering diamonds once; an offline store
## or ad giving nothing (x2 hidden, the revive ad choice hidden, no CONTINUE? without diamonds). Run headless:
##   godot --headless --path . --script res://tests/ads_store_check.gd

var dia_keep := 0
const AdRules := preload("res://scripts/ad_rules.gd")
const Shop := preload("res://scripts/shop.gd")
const Diamonds := preload("res://scripts/diamonds.gd")
const Ads := preload("res://scripts/ads.gd")
const Store := preload("res://scripts/store.gd")

var fails := 0
var main: Node
var frames := 0
var step := 0
var t_mark := 0
var shown0 := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	# --- rules
	var r = AdRules.new()
	r.ensure_first_day("2027-01-01")
	r.ensure_first_day("2027-01-09")
	_ok(r.first_day == "2027-01-01", "first day set once")
	for i in AdRules.FREE_RUNS:
		r.note_game_over()
	_ok(not r.should_show("2027-01-01", 10000.0, false), "never in the first %d runs" % AdRules.FREE_RUNS)
	r.note_game_over()
	_ok(r.should_show("2027-01-01", 10000.0, false), "from run %d on, also on the install day" % (AdRules.FREE_RUNS + 1))
	r.runs = 30
	_ok(not r.should_show("2027-01-02", 10000.0, true), "never on a NEW BEST")
	r.note_full_screen(9900.0)
	_ok(not r.should_show("2027-01-02", 10000.0, false), "not within %d s of any ad" % int(AdRules.GAP_AFTER_ANY))
	_ok(r.should_show("2027-01-02", 9900.0 + AdRules.GAP_AFTER_ANY + 1.0, false), "allowed again after the gap")
	r.note_interstitial("2027-01-02", 20000.0)
	_ok(r.since_ad == 0 and not r.should_show("2027-01-02", 30000.0, false), "count starts over")
	r.note_game_over()
	r.note_game_over()
	_ok(not r.should_show("2027-01-02", 30000.0, false), "not on the 2nd game over")
	r.note_game_over()
	_ok(r.should_show("2027-01-02", 30000.0, false), "on the 3rd game over")
	# 3 quick game overs inside the gap: no ad yet, it comes at the first game over past the gap
	r.note_interstitial("2027-01-02", 40000.0)
	for i in 3:
		r.note_game_over()
	_ok(not r.should_show("2027-01-02", 40000.0 + 60.0, false), "3rd game over but only 60 s since the last ad: waits")
	r.note_game_over()
	_ok(r.should_show("2027-01-02", 40000.0 + AdRules.GAP_AFTER_ANY + 1.0, false), "next game over past the gap: shows")
	var t := 50000.0
	for i in 30:
		r.note_interstitial("2027-01-03", t)
		t += AdRules.GAP_AFTER_ANY + 1.0
	r.since_ad = 9
	_ok(r.should_show("2027-01-03", t, false), "no daily maximum")
	var cf := ConfigFile.new()
	r.save_to(cf)
	var r2 = AdRules.new()
	r2.load_from(cf)
	_ok(r2.first_day == r.first_day and r2.runs == r.runs and r2.today_count == r.today_count and r2.since_ad == 9, "rules save and load")

	# --- delivery once per token
	var s = Shop.new()
	var d = Diamonds.new()
	_ok(s.grant("dia_200", "tok-a", d) and d.count == 200, "pack delivered")
	_ok(s.grant("dia_200", "tok-a", d) and d.count == 200, "same token never paid twice")
	_ok(s.grant("dia_30", "tok-b", d) and d.count == 230, "another token pays")
	_ok(not s.grant("nonsense", "tok-c", d) and d.count == 230, "unknown product gives nothing")
	_ok(s.grant("no_ads", "tok-d", d) and s.no_ads and not s.interstitials_allowed(), "NO ADS delivered")
	var cf2 := ConfigFile.new()
	s.save_to(cf2)
	var s2 = Shop.new()
	s2.load_from(cf2)
	_ok(s2.tokens.has("tok-a") and s2.no_ads, "tokens and NO ADS saved")

	# --- the game
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	var sc := ConfigFile.new()
	sc.set_value("progress", "first_game_done", true)
	sc.set_value("record", "score", 2000)
	sc.set_value("diamonds", "count", 25)
	sc.set_value("diamonds", "started", true)
	sc.set_value("diamonds", "login_date", "2999-01-05")
	sc.set_value("ads", "first_day", "2999-01-01")
	sc.set_value("ads", "runs", 30)
	sc.set_value("ads", "since_ad", 1)
	sc.save("user://save.cfg")
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "play")
	main.set("day_override", "2999-01-05")
	root.add_child(main)
	current_scene = main


## One run ending with `sc` points, straight to its settled game over card
func _game_over(sc: int) -> void:
	main.call("_reset")
	main.call("_throw")
	main.set("score", sc)
	main.call("_sink", "SPLASH!")


func _process(_delta: float) -> bool:
	frames += 1
	match step:
		0:
			if frames < 20:
				return false
			shown0 = Ads.stub_interstitials
			_game_over(100)
			step = 1
		1:
			if main.get("state") == 3:
				main.call("_finish_result")
				_ok(int(main.get("ad_rules").since_ad) == 2, "game over counted")
				main.call("_leave_result", false)
				_ok(Ads.stub_interstitials == shown0, "no interstitial on the 2nd game over")
				step = 2
		2:
			if main.get("state") != 3:
				_game_over(100)
				step = 3
		3:
			if main.get("state") == 3:
				main.call("_finish_result")
				main.call("_leave_result", false)
				step = 4
				t_mark = frames
		4:
			if frames - t_mark > 10:
				_ok(Ads.stub_interstitials == shown0 + 1, "interstitial on the 3rd game over")
				_ok(int(main.get("ad_rules").since_ad) == 0 and int(main.get("ad_rules").today_count) == 1, "count starts over, day counted")
				_ok(main.get("state") != 3 and not main.get("ad_busy"), "the run goes on after it")
				# NEW BEST: no interstitial even when due
				main.get("ad_rules").since_ad = 5
				main.get("ad_rules").last_full_at = 0.0
				Ads.last_full_screen_at = 0.0
				_game_over(2500)
				step = 5
		5:
			if main.get("state") == 3:
				main.call("_finish_result")
				_ok(main.get("result_new_best"), "card is a NEW BEST")
				main.call("_leave_result", false)
				_ok(Ads.stub_interstitials == shown0 + 1, "no interstitial on a NEW BEST")
				step = 6
		6:
			if main.get("state") != 3:
				# x2 (a rewarded ad) then leaving: no interstitial right after it
				_game_over(1000)
				step = 7
		7:
			if main.get("state") == 3:
				main.call("_finish_result")
				_ok(main.get("x2_btn").visible, "x2 offered (ad ready)")
				main.call("_use_x2")
				step = 8
				t_mark = frames
		8:
			if frames - t_mark > 60:
				main.call("_leave_result", false)
				_ok(Ads.stub_interstitials == shown0 + 1, "no interstitial right after a rewarded ad")
				step = 9
		9:
			if main.get("state") != 3:
				# NO ADS: never
				main.get("shop").no_ads = true
				main.get("ad_rules").since_ad = 5
				main.get("ad_rules").last_full_at = 0.0
				Ads.last_full_screen_at = 0.0
				_game_over(100)
				step = 10
		10:
			if main.get("state") == 3:
				main.call("_finish_result")
				main.call("_leave_result", false)
				_ok(Ads.stub_interstitials == shown0 + 1, "no interstitial with NO ADS")
				main.get("shop").no_ads = false
				step = 11
		11:
			if main.get("state") != 3:
				# Offline: no ad loaded -> x2 hidden, interstitial skipped, count kept
				Ads.stub_offline = true
				main.get("ad_rules").since_ad = 5
				_game_over(1000)
				step = 12
		12:
			if main.get("state") == 3:
				main.call("_finish_result")
				_ok(not main.get("x2_btn").visible, "offline: no x2")
				main.call("_leave_result", false)
				_ok(Ads.stub_interstitials == shown0 + 1 and int(main.get("ad_rules").since_ad) == 6, "offline: no interstitial, count kept")
				main.call("_reset")
				main.call("_throw")
				main.set("score", 1500)
				main.call("_sink", "SPLASH!")
				step = 13
				t_mark = frames
		13:
			if main.get("cont_active"):
				_ok(not main.get("cont_ad_btn").visible and main.get("cont_dia_btn").visible, "offline with diamonds: only the diamond revive")
				main.call("_skip_continue")
				# Offline and too few diamonds: no CONTINUE? at all, straight to game over
				dia_keep = int(main.get("dia").count)
				main.get("dia").count = 0
				main.call("_reset")
				main.call("_throw")
				main.set("score", 1500)
				main.call("_sink", "SPLASH!")
				step = 16
				t_mark = frames
			elif frames - t_mark > 400:
				_ok(false, "CONTINUE? offered")
				step = 20
		14:
			# Purchases (stub store): delivered once through main, saved
			var c0: int = main.get("dia").count
			Store.buy(self, "dia_70", func(ok: bool) -> void:
				_ok(ok and int(main.get("dia").count) == c0 + 70, "stub purchase delivers 70 diamonds")
				var cf := ConfigFile.new()
				cf.load("user://save.cfg")
				_ok(int(cf.get_value("diamonds", "count", 0)) == c0 + 70 and Array(cf.get_value("shop", "tokens", [])).size() == 1, "saved with its token")
				Store.stub_offline = true
				Store.buy(self, "dia_1000", func(ok2: bool) -> void:
					_ok(not ok2 and int(main.get("dia").count) == c0 + 70, "offline store: nothing given")
					_ok(not Store.can_buy("dia_1000"), "offline store: cannot buy")
					Store.stub_offline = false
					Store.buy(self, "no_ads", func(ok3: bool) -> void:
						_ok(ok3 and main.get("shop").no_ads, "NO ADS bought")
						step = 20)))
			step = 15
		16:
			if main.get("cont_active"):
				_ok(false, "offline, no diamonds: no CONTINUE?")
				step = 20
			elif main.get("state") == 3:
				_ok(true, "offline, no diamonds: straight to game over")
				main.get("dia").count = dia_keep
				main.call("_finish_result")
				main.call("_leave_result", false)
				Ads.stub_offline = false
				step = 14
			elif frames - t_mark > 400:
				_ok(false, "offline, no diamonds: game over")
				step = 20
		20:
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			print("ads_store_check: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
			quit(1 if fails > 0 else 0)
			return true
	return false
