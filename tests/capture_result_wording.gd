extends SceneTree
## Stills of the game over card's wording in every line case (NEW BEST, map line, levels, NEW
## creatures, GOAL, diamonds, x2 offered / used, a huge run). The lines are built with the same
## helpers the game uses, so a wording change shows here too. Needs a window, throwaway save. Run:
##   xvfb-run -s "-screen 0 1080x2400x24" godot --path . --rendering-driver opengl3 --resolution 1080x2400 \
##     --script res://tests/capture_result_wording.gd -- --theme=8 --out=/tmp/shots --tag=2400

const Gold := preload("res://scripts/gold.gd")
const MapMix := preload("res://scripts/map_mix.gd")
const Mastery := preload("res://scripts/mastery.gd")
const AlbumScript := preload("res://scripts/album.gd")

var out_dir := "user://shots"
var tag := ""
var main: Node
var frames := 0
var idx := 0
var cases := []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		if a.begins_with("--tag="):
			tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _space_icons(n: int) -> Array:
	var out := []
	for e in AlbumScript.of_map("space").slice(0, n):
		out.append(String(e["id"]))
	return out


func _lines(score: int, meters: int, new_best: bool, extra: Array) -> Array:
	var lines := Gold.breakdown({"score": score, "new_best": new_best})
	var m := MapMix.gold_line(MapMix.profile("space"), meters)
	if not m.is_empty():
		lines.insert(1, m)
	lines.append_array(extra)
	return lines


func _build_cases() -> void:
	var level := func(a: int, b: int) -> Dictionary:
		return {"label": "LEVEL %d > %d" % [a, b] if a > 0 else "LEVEL %d" % b, "count": 0, "gold": 46}
	var found := func(n: int) -> Dictionary:
		return {"label": "NEW", "count": n, "gold": 5 * n, "icons": _space_icons(n)}
	cases = [
		{"name": "1_new_best", "score": 5430, "best": true, "x2": true,
			"lines": _lines(5430, 1380, true, [level.call(7, 8), found.call(2)])},
		{"name": "2_plain", "score": 412, "best": false, "x2": true, "lines": _lines(412, 300, false, [])},
		{"name": "3_x2_used", "score": 1640, "best": false, "x2": false, "doubled": true,
			"lines": _lines(1640, 760, false, [{"label": "GOAL", "count": 0, "gold": 0, "no_gold": true}])},
		{"name": "4_mastery_diamonds", "score": 2210, "best": false, "x2": true,
			"lines": _lines(2210, 980, false, [
				{"label": Mastery.title(Mastery.MAX), "count": 0, "gold": 250, "icons": [Mastery.art_id("stone_classic", Mastery.MAX)]},
				found.call(1), {"label": "GOAL  x2", "count": 0, "gold": 0, "no_gold": true},
				{"label": "MASTER  LEGENDARY", "count": 0, "gold": 0, "dia": 30}])},
		{"name": "5_huge", "score": 99999, "best": true, "x2": true,
			"lines": _lines(99999, 24750, true, [level.call(12, 15),
				{"label": Mastery.title(3), "count": 0, "gold": 100, "icons": [Mastery.art_id("stone_classic", 3)]},
				found.call(3), {"label": "GOAL  x3", "count": 0, "gold": 0, "no_gold": true},
				{"label": "MASTER  LEGENDARY x2", "count": 0, "gold": 0, "dia": 60}])},
	]


func _open(c: Dictionary) -> void:
	main.set("first_run", false)
	main.call("_show_screen", "play")
	main.set("best_score", 1 if c["best"] else 999999)
	main.set("score", c["score"])
	main.call("_show_result")
	main.call("_finish_result")
	# Capture only: show this case's lines on the real card
	var lines: Array = c["lines"]
	if c.get("doubled", false):
		lines[0]["gold"] = int(lines[0]["gold"]) * 2
	main.call("_fill_result_lines", lines)
	for l in main.get("result_lines").get_children():
		l.modulate.a = 1.0
	main.get("result_total").modulate.a = 1.0
	main.get("result_total_label").text = "+%d" % Gold.total(lines)
	main.get("result_score").text = str(c["score"])
	main.get("result_ribbon").visible = c["best"]
	main.get("result_ribbon").scale = Vector2.ONE
	main.call("_set_x2", c["x2"])
	main.get("x2_btn").scale = Vector2.ONE


func _process(_delta: float) -> bool:
	frames += 1
	var step := frames - 60
	if step < 0:
		return false
	if step == 0:
		_build_cases()
		if main.get("missions_root").visible:
			main.get("missions_root").closed.emit()
		if main.get("login_open"):
			main.call("_snooze_login")
	var phase := step % 60
	if phase == 10:
		if idx >= cases.size():
			for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
			return true
		_open(cases[idx])
	elif phase == 50:
		var name: String = cases[idx]["name"] + ("_" + tag if tag != "" else "")
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
		print("saved ", name)
		idx += 1
	return false
