extends SceneTree
## Game over taps. Run headless:
##   godot --headless --path . --script res://tests/result_tap_check.gd
##
## A. Plain card (no x2): every tap in the first RESULT_OPEN_GUARD (1 s) is ignored; after it a
##    tap while the gold count-up runs only fast-forwards it (rows, total and coins land at once);
##    an instant second tap is held off by a short guard; then a tap on empty space starts the
##    next run. Gold is in the save before any tap.
## B. Card with an unused x2: taps on empty space never close it; RETRY still starts a new run.
##    Once x2 is used, empty space closes the card again.
## C. CONTINUE? running out: taps made during it, and right as the card opens, do not leak into
##    the card (no fast-forward, no close).
## D. The X on CONTINUE?: ignored for a moment after the offer appears, then it opens the card at
##    once; the X tap and taps right after it do not reach the card. Android back does the same.

const Ads := preload("res://scripts/ads.gd")
var main: Node
var fails := 0


func _initialize() -> void:
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "play")
	root.add_child(main)
	current_scene = main
	_run.call_deferred()


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _tap_at(p: Vector2) -> void:
	var t := InputEventScreenTouch.new()
	t.pressed = true
	t.position = p
	main.call("_unhandled_input", t)


## Empty space above the card
func _tap() -> void:
	_tap_at(Vector2(540, 300))


func _tap_on(c: Control) -> void:
	_tap_at(c.get_global_rect().get_center())


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _saved_gold() -> int:
	var cf := ConfigFile.new()
	cf.load("user://save.cfg")
	return int(cf.get_value("gold", "coins", -1))


func _state() -> int:
	return int(main.get("state"))


func _open_card(score: int) -> void:
	main.set("best_score", 99999)
	main.set("skips", 34)
	main.set("perfects", 20)
	main.set("rush_clears", 1)
	main.set("score", score)
	main.call("_show_result")


func _run() -> void:
	await _wait(0.5)
	var RESULT: int = main.State.RESULT
	var guard: float = main.RESULT_OPEN_GUARD
	_check(guard >= 1.0, "open guard is about a second (%.2f s)" % guard)

	# ---------------------------------------------------------------- A. plain card
	# No ad to show: no x2 on this card
	Ads.stub_offline = true
	_open_card(214)
	_check(_saved_gold() == int(main.get("result_earned")) and _saved_gold() > 0, "gold saved as soon as the card opens (%d)" % _saved_gold())
	_check(not main.get("x2_btn").visible, "no ad ready: no x2")
	# Taps carried over from the run: ignored, the count-up is not even fast-forwarded
	_tap()
	_check(_state() == RESULT and not main.get("result_settled"), "tap right as the card opens is ignored")
	await _wait(0.7)
	_tap()
	_tap_on(main.get("btn_retry"))
	_check(_state() == RESULT and not main.get("result_settled"), "taps at 0.7 s (empty space and RETRY) are ignored")
	await _wait(guard - 0.7 + 0.05)
	_check(not main.get("result_settled"), "still counting just after the open guard")
	_tap()
	_check(_state() == RESULT, "first tap after the guard does not close the card")
	_check(main.get("result_settled"), "first tap after the guard fast-forwards to the end")
	var all_rows := true
	for l in main.get("result_lines").get_children():
		all_rows = all_rows and l.modulate.a == 1.0
	_check(all_rows, "all gold rows visible")
	_check(main.get("result_total_label").text == "+%d" % main.get("result_earned"), "total shows its final value")
	_check(main.get("result_score").text == "214", "score shows its final value")
	_tap()
	_check(_state() == RESULT, "an instant second tap is held off")
	await _wait(0.3)
	_check(main.get("gold_label").text == str(main.get("gold")), "counter reached the new gold (%s)" % main.get("gold_label").text)
	_tap()
	_check(_state() != RESULT, "tap on empty space of the settled card (no x2) starts the next run")

	Ads.stub_offline = false

	# ---------------------------------------------------------------- B. unused x2
	await _wait(0.3)
	_open_card(1500)
	await _wait(guard + 0.05)
	_tap()
	_check(main.get("result_settled"), "x2 card: tap after the guard fast-forwards")
	_check(main.get("x2_btn").visible, "x2 is offered (SCORE gold %d)" % main.get("result_score_gold"))
	await _wait(0.3)
	_tap()
	_check(_state() == RESULT, "x2 waiting: tap on empty space does not restart")
	await _wait(0.3)
	_tap_at(Vector2(60, 1800))
	_check(_state() == RESULT, "x2 waiting: tap low on empty space does not restart either")
	_tap_on(main.get("btn_retry"))
	_check(_state() != RESULT, "x2 waiting: RETRY starts a new run")

	# x2 used: empty space closes the card again
	await _wait(0.3)
	_open_card(1500)
	await _wait(guard + 0.05)
	_tap()
	await _wait(0.3)
	_tap_on(main.get("x2_btn"))
	_check(main.get("x2_busy"), "x2 tapped: the ad runs")
	_tap()
	_check(_state() == RESULT, "tap on empty space during the x2 ad does nothing")
	await _wait(0.8)
	_check(not main.get("x2_btn").visible and not main.get("x2_busy"), "x2 used and gone")
	_tap()
	_check(_state() != RESULT, "after x2 is used, empty space starts the next run again")

	# ---------------------------------------------------------------- C. CONTINUE? leak
	await _wait(0.3)
	main.set("best_score", 99999)
	main.set("score", 800)
	main.set("state", main.State.SINKING)
	main.call("_offer_continue")
	_tap()
	_check(_state() == main.State.SINKING and main.get("cont_active"), "tap on empty space during CONTINUE? does nothing")
	# Time runs out: the card opens; a tap in the same moment must not reach it
	main.call("_update_continue", 100.0)
	_check(_state() == RESULT, "CONTINUE? ran out: the card opens")
	_tap()
	_check(not main.get("result_settled"), "tap carried over from CONTINUE? does not fast-forward the card")
	await _wait(0.5)
	_tap()
	_check(_state() == RESULT and not main.get("result_settled"), "tap 0.5 s after CONTINUE? is still ignored")

	# ---------------------------------------------------------------- D. CONTINUE? X
	await _wait(guard + 0.3)
	_tap()
	await _wait(0.3)
	_tap()
	await _wait(0.3)
	main.set("score", 800)
	main.set("state", main.State.SINKING)
	main.call("_offer_continue")
	var x: Control = main.get("cont_close")
	_check(x.visible and x.is_visible_in_tree(), "CONTINUE? shows the X")
	var row_bottom: float = maxf(main.get("cont_dia_btn").get_global_rect().end.y, main.get("cont_ad_btn").get_global_rect().end.y)
	_check(x.get_global_rect().position.y >= row_bottom + 40.0, "X sits under the two choices with a gap")
	_tap_on(x)
	_check(main.get("cont_active") and _state() == main.State.SINKING, "X tapped right as CONTINUE? appears is ignored")
	await _wait(main.CONT_CLOSE_GUARD + 0.05)
	_tap_on(x)
	_check(not main.get("cont_active") and _state() == RESULT, "X opens the game over card at once")
	_tap()
	_tap_on(main.get("btn_retry"))
	_check(_state() == RESULT and not main.get("result_settled"), "taps right after the X do not reach the card")
	await _wait(guard + 0.05)
	_tap()
	_check(_state() == RESULT and main.get("result_settled"), "after the guard the card fast-forwards as usual")
	await _wait(0.3)
	_tap_on(main.get("btn_home"))
	await _wait(0.5)
	# A tap anywhere outside the two choices = X (after the same open guard)
	if main.get("login_open"):
		main.call("_snooze_login")
	main.set("score", 800)
	main.set("state", main.State.SINKING)
	main.call("_offer_continue")
	_tap()
	_check(main.get("cont_active"), "empty-space tap right as CONTINUE? appears is ignored")
	await _wait(main.CONT_CLOSE_GUARD + 0.05)
	_tap()
	_check(not main.get("cont_active") and _state() == RESULT, "empty-space tap on CONTINUE? opens the game over card")
	_tap()
	_check(_state() == RESULT and not main.get("result_settled"), "taps right after it do not reach the card")
	await _wait(guard + 0.05)
	_tap()
	await _wait(0.3)
	_tap_on(main.get("btn_home"))
	await _wait(0.5)
	# Android back on CONTINUE? = X
	main.set("score", 800)
	main.set("state", main.State.SINKING)
	main.call("_offer_continue")
	await _wait(main.CONT_CLOSE_GUARD + 0.05)
	main.call("_on_back")
	_check(not main.get("cont_active") and _state() == RESULT, "Android back on CONTINUE? opens the card")

	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)
