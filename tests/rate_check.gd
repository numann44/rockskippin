extends SceneTree
## Checks the store-rating rules in scripts/rate.gd: nobody is asked before MIN_RUNS runs on
## MIN_DAYS different days, only a NEW BEST makes the ask pending, the ask waits COOLDOWN_DAYS,
## the RATE button stops it for good, and the save round-trips. Run:
##   godot --headless --path . --script res://tests/rate_check.gd

const RateScript := preload("res://scripts/rate.gd")

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	var r = RateScript.new()
	var now := 1_800_000_000.0
	for i in RateScript.MIN_RUNS:
		r.note_run("2026-12-01" if i < 10 else "2026-12-02")
	_check(r.runs == RateScript.MIN_RUNS and r.days == 2, "runs and distinct days counted")
	r.on_run_end(true, now)
	_check(not r.pending, "not asked before %d days" % RateScript.MIN_DAYS)
	r.note_run("2026-12-03")
	r.on_run_end(false, now)
	_check(not r.pending, "a run without NEW BEST never asks")
	r.on_run_end(true, now)
	_check(r.pending, "NEW BEST after enough days and runs makes the ask pending")
	_check(r.request_review(self, now) and not r.pending and r.last_prompt == now, "ask sent once (stub without the plugin)")
	_check(not r.request_review(self, now), "no second ask without a new NEW BEST")
	r.on_run_end(true, now + 30 * 86400.0)
	_check(not r.pending, "no ask again within %d days" % RateScript.COOLDOWN_DAYS)
	r.on_run_end(true, now + (RateScript.COOLDOWN_DAYS + 1) * 86400.0)
	_check(r.pending, "asked again after the cooldown")
	r.rated = true
	r.pending = false
	r.on_run_end(true, now + 400 * 86400.0)
	_check(not r.pending, "never asked after the player used RATE")
	var cf := ConfigFile.new()
	r.save_to(cf)
	var r2 = RateScript.new()
	r2.load_from(cf)
	_check(r2.runs == r.runs and r2.days == r.days and r2.rated and r2.last_prompt == r.last_prompt and r2.last_day == r.last_day, "save round-trip")
	var mail: String = r.mail_url("0.1.40")
	_check(mail.begins_with("mailto:") and mail.contains("subject=Rock%20Skippin") and mail.contains("0.1.40"), "mail link has subject and version")
	_check(r.store_url().contains("com.rockskippin.game"), "store link points at the game")
	print("rate_check: %s" % ("ALL PASS" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
