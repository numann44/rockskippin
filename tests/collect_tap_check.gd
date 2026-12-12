extends SceneTree
## Collecting mission rewards with real finger taps (Viewport.push_input, like menu_tap_check):
## each reward is paid exactly once whatever the order, and the all-3 bonus pays only its own gold.
## The bonus COLLECT shows only once all 3 missions are collected (with one still waiting it read as
## "collect all"). Scenarios: 1 collected, 2 collected (bonus must stay hidden), all singly in any
## order, and a restart (save + load into a fresh missions object) between collects.
## Never writes the real save.
##   godot --headless --path . -s tests/collect_tap_check.gd

const Missions := preload("res://scripts/missions.gd")

var main: Node
var frames := 0
var fails := 0
var step := 0
var wait := 0
var scen := 0
var plan: Array = []
var gold0 := 0
var expect_gold := 0
var jitter := [Vector2(3, -2), Vector2(-4, 5), Vector2(6, 2), Vector2(-2, -7)]
## Each scenario: the taps in order; "R" = restart (save, load) before the next tap
var SCENARIOS := [
	[0, 1, 2, -1],
	[2, 0, 1, -1],
	[1, 2, 0, -1],
	[0, "R", 1, "R", 2, "R", -1],
	[1, 0, "R", 2, -1],
]


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "title")
	root.add_child(main)
	current_scene = main


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("FAIL " + what)
		fails += 1


func _win(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func _touch(pos: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = pressed
	t.position = _win(pos)
	root.push_input(t)


func _drag(to: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = _win(to)
	root.push_input(d)


func _finger_tap(c: Control) -> void:
	var p: Vector2 = c.get_global_rect().get_center()
	_touch(p, true)
	var at := p
	for j in jitter:
		at = p + j
		_drag(at)
	_touch(at, false)


func _setup() -> void:
	var ms = main.get("missions")
	main.set("save_disabled", true)
	main.set("day_override", "2026-12-11")
	main.set("first_game_done", true)
	main.set("gold", 1000)
	ms.done_total = 4
	ms.day = "2026-12-11"
	ms.auto_opened = "2026-12-11"
	ms.all_paid = false
	ms.list = [
		{"tpl": "g_meters", "target": 450, "thr": "", "map": "", "have": 450, "done": true, "paid": false},
		{"tpl": "t_perfects", "target": 40, "thr": "stone_classic", "map": "", "have": 40, "done": true, "paid": false, "hard": true},
		{"tpl": "m_day_meters", "target": 1900, "thr": "", "map": "lake_morning", "have": 1900, "done": true, "paid": false},
	]
	gold0 = 1000
	expect_gold = 1000
	main.call("_show_screen", "menu")
	main.call("_open_missions")


func _expected(i: int) -> int:
	var ms = main.get("missions")
	if i < 0:
		return Missions.ALL_DONE_BONUS
	var m: Dictionary = ms.list[i]
	var g := Missions.gold_of(m)
	var r: int = ms.rank()
	var after: int = 1 + (ms.done_total + 1) / Missions.MISSIONS_PER_RANK
	if after > r:
		g += Missions.rank_gold(after)
	return g


func _restart() -> void:
	# What an app restart does to the missions: save to disk, a fresh object loads it
	var ms = main.get("missions")
	var cf := ConfigFile.new()
	ms.save_to(cf)
	var fresh = Missions.new()
	fresh.load_from(cf)
	main.set("missions", fresh)
	main.get("missions_root").refresh()


func _process(_delta: float) -> bool:
	frames += 1
	if wait > 0:
		wait -= 1
		return false
	if frames < 10:
		return false
	var ms = main.get("missions")
	var scr = main.get("missions_root")
	if plan.is_empty():
		if step > 0:
			# Scenario over: everything paid once
			_check(int(main.get("gold")) == expect_gold, "scenario %d: gold %d, expected %d" % [scen, main.get("gold"), expect_gold])
			_check(ms.to_collect() == 0, "scenario %d: nothing left to collect" % scen)
			_check(ms.done_total == 7, "scenario %d: done_total %d (4 + 3)" % [scen, ms.done_total])
			scen += 1
		if scen >= SCENARIOS.size():
			print("collect_tap_check: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
			quit(1 if fails > 0 else 0)
			return true
		_setup()
		plan = SCENARIOS[scen].duplicate()
		step += 1
		wait = 20
		return false
	var a = plan.pop_front()
	if typeof(a) == TYPE_STRING:
		_restart()
		wait = 5
		return false
	var i: int = a
	if i < 0 and Missions.ALL_DONE_BONUS <= 0:
		# No all-3 bonus in this build: its COLLECT must stay hidden and pay nothing
		_check(not scr._bonus_collect.visible and not ms.can_collect_bonus(), "scenario %d: no bonus COLLECT" % scen)
		return false
	var btn: Control = scr._bonus_collect if i < 0 else scr._collects[i]
	_check(btn != null and btn.is_visible_in_tree(), "scenario %d: COLLECT for %d shown" % [scen, i])
	if btn == null:
		return false
	# Nothing else collectable may hide under this finger
	var before_paid := []
	for m in ms.list:
		before_paid.append(bool(m.get("paid", false)))
	var bonus_before: bool = ms.all_paid
	expect_gold += _expected(i)
	_finger_tap(btn)
	for k in ms.list.size():
		if k != i:
			_check(bool(ms.list[k].get("paid", false)) == before_paid[k], "scenario %d: tap %d changed mission %d" % [scen, i, k])
	if i >= 0:
		_check(bool(ms.list[i]["paid"]), "scenario %d: mission %d paid" % [scen, i])
		_check(ms.all_paid == bonus_before, "scenario %d: tap %d touched the bonus" % [scen, i])
	else:
		_check(ms.all_paid, "scenario %d: bonus paid" % scen)
	var unpaid := 0
	for m in ms.list:
		if not bool(m.get("paid", false)):
			unpaid += 1
	_check(scr._bonus_collect.visible == (Missions.ALL_DONE_BONUS > 0 and unpaid == 0 and not ms.all_paid), "scenario %d after tap %d: bonus COLLECT shown only once all 3 are collected" % [scen, i])
	# A tap where the bonus COLLECT would be does nothing while it is hidden
	if unpaid > 0:
		var g_now: int = main.get("gold")
		main.call("_collect_mission", -1, scr._bonus_collect)
		_check(int(main.get("gold")) == g_now and not ms.all_paid, "scenario %d: bonus not payable with %d missions waiting" % [scen, unpaid])
	_check(int(main.get("gold")) == expect_gold, "scenario %d after tap %d: gold %d, expected %d" % [scen, i, main.get("gold"), expect_gold])
	wait = 8
	return false
