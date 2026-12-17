extends SceneTree
## Every interface screen at every phone shape: stills for review sheets and a layout check that fails
## when text leaves the screen or the safe area, or two pieces of text overlap.
##
## Shapes (all 1080 wide, the game's width): 16:9, 18:9, 19.5:9, 20:9, 21:9, plus a notch phone
## (iPhone-like 19.5:9, cutout 162 + home bar 93) and a punch-hole Android 20:9 (110 + 48).
##
## Check (no window needed, exits 1 on any fault):
##   godot --headless --fixed-fps 60 --path . --script res://tests/screen_fit.gd -- --check
## Stills (needs a window), one folder per shape:
##   xvfb-run -s "-screen 0 1080x2600x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1080x1920 \
##     --script res://tests/screen_fit.gd -- --out=/tmp/fit
## --fixed-fps 60 makes every frame 1/60 s, so the screens have finished their open animations when
## they are checked (headless runs frames far faster than real time otherwise).
## Then: python3 tools/fit_sheet.py <out> <sheets> for one review sheet per screen.
## Narrow it with --sizes=16x9,21x9 and --screens=menu,daily. Never keeps the save it writes.

const SIZES := [
	{"id": "16x9", "h": 1920, "top": 0, "bot": 0},
	{"id": "18x9", "h": 2160, "top": 0, "bot": 0},
	{"id": "19.5x9", "h": 2340, "top": 0, "bot": 0},
	{"id": "20x9", "h": 2400, "top": 0, "bot": 0},
	{"id": "21x9", "h": 2520, "top": 0, "bot": 0},
	{"id": "notch", "h": 2340, "top": 162, "bot": 93},
	{"id": "punch", "h": 2400, "top": 110, "bot": 48},
]

## How close text may come to the screen's left and right edges
const SIDE_MARGIN := 32.0
## How close a picture or button may come to the screen's left and right edges
const ICON_SIDE := 8.0

var out_dir := ""
var check := false
var only_sizes := []
var only_screens := []
var main: Node
var faults := []
var shots := 0
var size_now: Dictionary


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a == "--check":
			check = true
		elif a.begins_with("--sizes="):
			only_sizes = a.get_slice("=", 1).split(",")
		elif a.begins_with("--screens="):
			only_screens = a.get_slice("=", 1).split(",")
	if out_dir == "" and not check:
		check = true
	_run()


func _process(_d: float) -> bool:
	return false


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _want(screen: String) -> bool:
	return only_screens.is_empty() or only_screens.has(screen)


func _clear_save() -> void:
	for f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


## A save of a player some days in: gold, diamonds, a few stones with PERFECTs, album finds and
## enough past runs for the DIAMOND mission
func _write_save() -> void:
	_clear_save()
	var cf := ConfigFile.new()
	cf.set_value("progress", "first_game_done", true)
	cf.set_value("record", "score", 2400)
	cf.set_value("gold", "coins", 1200)
	cf.set_value("diamonds", "count", 34)
	cf.set_value("diamonds", "started", true)
	cf.set_value("diamonds", "login_step", 3)
	cf.set_value("diamonds", "login_date", "2000-01-01")
	cf.set_value("progress", "throwable_perfects", {"stone_classic": 620})
	# Every shape starts on the same map and stone (WORLDS moves the map during the walk)
	cf.set_value("maps", "last", "lake_morning")
	cf.set_value("settings", "throwable", "stone_classic")
	var hist := []
	for i in 8:
		hist.append({"meters": 160 + i * 10, "score": 900 + i * 40, "perfects": 9, "streak": 4,
			"flights": 1, "rush_clears": 0, "skips": 22})
	cf.set_value("missions", "history", hist)
	cf.save("user://save.cfg")


func _make_main(screen: String) -> void:
	if main:
		main.queue_free()
		await process_frame
		await process_frame
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", screen)
	root.add_child(main)
	current_scene = main
	await _wait(30)


func _run() -> void:
	await process_frame
	for sz in SIZES:
		if not only_sizes.is_empty() and not only_sizes.has(sz["id"]):
			continue
		size_now = sz
		root.size = Vector2i(1080, int(sz["h"]))
		var ms: GDScript = load("res://scripts/main.gd")
		ms.set("debug_safe", Vector2(float(sz["top"]), float(sz["bot"])))
		await _wait(3)
		if out_dir != "":
			DirAccess.make_dir_recursive_absolute("%s/%s" % [out_dir, sz["id"]])
		await _case()
	if main:
		main.queue_free()
	_clear_save()
	if check:
		for f in faults:
			print("FAULT ", f)
		print("screen_fit: %d screens checked, %d faults -> %s" % [shots, faults.size(), "FAIL" if faults.size() > 0 else "PASS"])
		quit(1 if faults.size() > 0 else 0)
	else:
		quit(0)


func _case() -> void:
	# First launch: TAP TO START over the scene, no save yet
	if _want("title"):
		_clear_save()
		await _make_main("title")
		await _snap("title")
	_write_save()
	await _make_main("menu")
	main.set("save_disabled", true)
	main.set("day_override", "2026-12-16")
	main.get("missions").auto_opened = "2026-12-16"
	await _wait(10)
	_close_popups()
	await _wait(20)
	_close_popups()
	await _wait(30)
	if _want("menu"):
		await _snap("menu")
	if _want("gift"):
		main.call("_open_login")
		await _wait(40)
		await _snap("gift")
		main.call("_snooze_login")
		await _wait(10)
	if _want("settings"):
		main.call("_open_settings", true)
		await _wait(20)
		await _snap("settings")
		main.call("_open_settings", false)
	if _want("howto"):
		main.get("howto_root").visible = true
		await _wait(20)
		await _snap("howto")
		main.get("howto_root").visible = false
	if _want("rate"):
		main.get("rate_root").open()
		await _wait(40)
		await _snap("rate")
		main.get("rate_root").close()
		await _wait(20)
	if _want("shop"):
		main.call("_open_shop")
		await _wait(40)
		await _snap("shop")
		main.get("shop_root").closed.emit()
		await _wait(20)
	if _want("topup") or _want("menu_locked"):
		main.call("_change_throwable", 1)
		await _wait(20)
		main.call("_change_throwable", 1)
		await _wait(40)
		if _want("menu_locked"):
			await _snap("menu_locked")
		if _want("topup"):
			main.call("_try_buy")
			await _wait(40)
			await _snap("topup")
			main.get("topup_root").close()
			await _wait(20)
		main.call("_change_throwable", -1)
		main.call("_change_throwable", -1)
		await _wait(30)
	if _want("worlds"):
		main.call("_open_maps", 0)
		await _wait(40)
		await _snap("worlds")
		main.call("_map_go", 2)
		await _wait(40)
		await _snap("worlds_locked")
		main.call("_show_screen", "menu")
		await _wait(20)
	if _want("album"):
		var album = main.get("album")
		var n := 0
		for e in album.of_map("lake_morning"):
			if n < 14:
				album.passed(String(e["id"]), 10)
			n += 1
		main.call("_open_album")
		await _wait(50)
		await _snap("album")
		# The top of the page: the COMPLETE ALBUM row
		main.get("album_root").get("_scroll").scroll_vertical = 0
		await _wait(40)
		await _snap("album_top")
		main.get("album_root").call("_open_big", album.of_map("lake_morning")[0])
		await _wait(40)
		await _snap("album_card")
		main.get("album_root").get("_big").visible = false
		main.get("album_root").closed.emit()
		main.call("_show_screen", "menu")
		await _wait(20)
	if _want("mastery"):
		main.call("_open_mastery")
		await _wait(50)
		await _snap("mastery")
		var mr = main.get("mastery_root")
		var stops = mr.get("_stops") if "_stops" in mr else null
		if mr.has_method("_step_hit") and stops:
			var r: Rect2 = mr.call("_step_hit", 1)
			mr.call("_pick_at", (stops as CanvasItem).get_global_transform() * r.get_center())
			await _wait(30)
			await _snap("mastery_pick")
		mr.closed.emit()
		main.call("_show_screen", "menu")
		await _wait(20)
	if _want("daily"):
		var ms = main.get("missions")
		main.call("_open_missions")
		await _wait(50)
		await _snap("daily_diamond")
		if not ms.long.is_empty():
			ms.long["have"] = int(ms.long["target"])
			ms.long["done"] = true
		if ms.list.size() > 0:
			ms.list[0]["have"] = int(ms.list[0]["target"])
			ms.list[0]["done"] = true
		main.get("missions_root").refresh()
		await _wait(30)
		await _snap("daily_collect")
		var keep_long: Dictionary = ms.long
		ms.long = {}
		main.get("missions_root").refresh()
		await _wait(30)
		await _snap("daily")
		ms.long = keep_long
		main.get("missions_root").closed.emit()
		main.call("_show_screen", "menu")
		await _wait(20)
	if _want("run") or _want("pause") or _want("continue") or _want("gameover"):
		await _run_screens()


func _close_popups() -> void:
	if main.get("missions_root").visible:
		main.get("missions_root").closed.emit()
	if main.get("login_open"):
		main.call("_snooze_login")
	if main.get("rate_root").visible:
		main.get("rate_root").close()


func _run_screens() -> void:
	main.call("_show_screen", "play")
	main.set("autoplay", true)
	main.call("_throw")
	await _wait(150)
	if _want("run"):
		await _snap("run")
	if _want("pause"):
		main.call("_set_paused", true)
		await _wait(20)
		await _snap("pause")
		main.call("_set_paused", false)
		await _wait(10)
	main.set("autoplay", false)
	main.set("first_run", false)
	main.set("score", 1640)
	main.set("best_score", 2400)
	if _want("continue"):
		main.call("_sink", "SPLASH!")
		# As in a real run: the offer comes once the stone has gone under and SPLASH! has faded
		await _wait(150)
		main.get("result_root").visible = false
		if not main.get("cont_active"):
			main.call("_offer_continue")
		await _wait(30)
		main.set("cont_left", 4.0)
		main.get("cont_root").modulate.a = 1.0
		await _wait(2)
		await _snap("continue")
		main.call("_end_continue")
		await _wait(5)
	if _want("gameover"):
		for v in ["plain", "best", "full"]:
			main.set("state", 0)
			main.call("_show_screen", "play")
			main.set("score", 3120 if v != "plain" else 214)
			main.set("best_score", 1 if v != "plain" else 999999)
			main.call("_show_result")
			await _wait(5)
			if v == "full":
				main.call("_fill_result_lines", [
					{"label": "SCORE", "count": 0, "gold": 1312},
					{"label": "QUICK", "count": 14, "gold": 70},
					{"label": "LEVEL 7 > 9", "count": 0, "gold": 450},
					{"label": "MASTER", "count": 0, "gold": 250, "icons": ["stone_classic"]},
					{"label": "NEW", "count": 3, "gold": 25, "icons": ["obs_manatee_nap", "obs_manatee_nap", "obs_manatee_nap"]},
					{"label": Loc.t("GOAL") + "  x3", "count": 0, "gold": 0, "no_gold": true},
					{"label": Loc.t("MASTER") + "  " + Loc.t("LEGENDARY"), "count": 0, "gold": 0, "dia": 15},
				])
			main.call("_finish_result")
			if v == "full":
				main.call("_set_x2", true)
			await _wait(60)
			await _snap("gameover_" + v)
			main.get("result_root").visible = false


func _snap(name: String) -> void:
	await process_frame
	shots += 1
	if out_dir != "":
		root.get_texture().get_image().save_jpg("%s/%s/%s.jpg" % [out_dir, size_now["id"], name], 0.88)
	if check:
		_check(name)


# ----------------------------------------------------------------- layout rules

## Every piece of visible text on screen that nothing drawn later covers: its drawn box (not the
## label's whole rect), clipped by any parent that clips (scroll lists)
func _texts() -> Array:
	var items := []
	_collect(root, 0, null, items)
	items.sort_custom(func(a, b): return a["layer"] < b["layer"] or (a["layer"] == b["layer"] and a["order"] < b["order"]))
	var out := []
	for i in items.size():
		var it: Dictionary = items[i]
		if it["kind"] != "text" and it["kind"] != "icon":
			continue
		var hidden := false
		for j in range(i + 1, items.size()):
			var c: Dictionary = items[j]
			if c["kind"] == "cover" and (c["rect"] as Rect2).encloses(it["rect"]) and not (it["node"] as Node).is_ancestor_of(c["node"]):
				hidden = true
				break
		if not hidden:
			out.append(it)
	return out


func _collect(n: Node, layer: int, clip, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is CanvasLayer:
		if not (n as CanvasLayer).visible:
			return
		layer = (n as CanvasLayer).layer
	if n is Control:
		var c := n as Control
		var gr := Rect2(c.get_global_transform_with_canvas().origin, c.size * c.get_global_transform_with_canvas().get_scale())
		var a := _alpha(c)
		if n is Label:
			var l := n as Label
			if l.text.strip_edges() != "" and a > 0.05 and not l.has_meta("fit_ignore"):
				var r := _ink(l)
				if clip != null:
					r = r.intersection(clip)
				if r.size.x > 1 and r.size.y > 1:
					out.append({"kind": "text", "node": l, "rect": r, "text": l.text.replace("\n", " "), "layer": layer, "order": out.size()})
		if n is TextureRect and a > 0.3 and gr.size.x < 540.0 and gr.size.y < 540.0 and not c.has_meta("fit_ignore"):
			var r2 := gr if clip == null else gr.intersection(clip)
			if r2.size.x > 1 and r2.size.y > 1:
				out.append({"kind": "icon", "node": c, "rect": r2, "text": "%s (%s)" % [c.name, (c as TextureRect).texture.resource_path.get_file() if (c as TextureRect).texture else "?"], "layer": layer, "order": out.size()})
		if a > 0.9 and (n is NinePatchRect or n is Panel or n is PanelContainer) or (n is ColorRect and (n as ColorRect).color.a * a > 0.35):
			out.append({"kind": "cover", "node": n, "rect": gr, "layer": layer, "order": out.size()})
		if c.clip_contents:
			clip = gr if clip == null else (clip as Rect2).intersection(gr)
	for ch in n.get_children():
		_collect(ch, layer, clip, out)


func _alpha(c: CanvasItem) -> float:
	var a := 1.0
	var n: Node = c
	while n:
		if n is CanvasItem:
			a *= (n as CanvasItem).modulate.a * (n as CanvasItem).self_modulate.a if n == c else (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a


## The box the label's words actually cover, in screen units
func _ink(l: Label) -> Rect2:
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var lines := l.get_line_count()
	var w := 0.0
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
		w = l.size.x
	else:
		for line in l.text.split("\n"):
			w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var h := float(lines) * font.get_height(fs) + float(maxi(0, lines - 1)) * l.get_theme_constant("line_spacing")
	var x := 0.0
	match l.horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			x = (l.size.x - w) / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			x = l.size.x - w
	var y := 0.0
	match l.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			y = (l.size.y - h) / 2.0
		VERTICAL_ALIGNMENT_BOTTOM:
			y = l.size.y - h
	# Letters are not as tall as the line: trim the empty part above and below
	var trim := float(fs) * 0.12
	var local := Rect2(x, y + trim, w, maxf(1.0, h - 2.0 * trim))
	return l.get_global_transform_with_canvas() * local


func _check(screen: String) -> void:
	var vp := root.get_visible_rect().size
	var top := float(size_now["top"])
	var bot := float(size_now["bot"])
	var safe := Rect2(SIDE_MARGIN, top, vp.x - 2.0 * SIDE_MARGIN, vp.y - top - bot)
	var all := _texts()
	var texts := all.filter(func(t): return t["kind"] == "text")
	var tag := "%s %s" % [size_now["id"], screen]
	for t in texts:
		var r: Rect2 = t["rect"]
		if r.end.x < 0 or r.position.x > vp.x or r.end.y < 0 or r.position.y > vp.y:
			continue # off screen on purpose (a page or card waiting at the side)
		if not safe.encloses(r.grow(-1.0)):
			faults.append("%s: \"%s\" outside the safe area (%s, screen %s)" % [tag, t["text"], _rs(r), _rs(Rect2(Vector2.ZERO, vp))])
	# Pictures and buttons: inside the safe area top and bottom, and not on the side edges
	for t in all:
		if t["kind"] != "icon":
			continue
		var r: Rect2 = t["rect"]
		if r.end.x < 0 or r.position.x > vp.x or r.end.y < 0 or r.position.y > vp.y:
			continue
		if r.position.y < top - 1.0 or r.end.y > vp.y - bot + 1.0 or r.position.x < ICON_SIDE or r.end.x > vp.x - ICON_SIDE:
			faults.append("%s: picture %s outside the safe area (%s)" % [tag, t["text"], _rs(r)])
	for i in texts.size():
		for j in range(i + 1, texts.size()):
			var a: Rect2 = texts[i]["rect"]
			var b: Rect2 = texts[j]["rect"]
			var ov := a.intersection(b)
			if ov.size.x > 4.0 and ov.size.y > 4.0:
				if _same_spot(texts[i]["node"], texts[j]["node"]):
					continue
				faults.append("%s: \"%s\" overlaps \"%s\"" % [tag, texts[i]["text"], texts[j]["text"]])


## Two labels drawn on top of each other on purpose (a shadow copy of the same word)
func _same_spot(a: Label, b: Label) -> bool:
	return a.text == b.text and a.get_global_rect().is_equal_approx(b.get_global_rect())


func _rs(r: Rect2) -> String:
	return "%d,%d %dx%d" % [r.position.x, r.position.y, r.size.x, r.size.y]
