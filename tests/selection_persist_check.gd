extends SceneTree
## Checks that the picked map and throwable survive closing and reopening the game, and that a
## saved pick that is no longer open (locked map or throwable) falls back to the default.
## Uses its own save (run it with a throwaway HOME):
##   HOME=/tmp/persist godot --headless --path . --script res://tests/selection_persist_check.gd

const Themes := preload("res://scripts/themes.gd")
const Throwables := preload("res://scripts/throwables.gd")
const Mastery := preload("res://scripts/mastery.gd")
const SAVE := "user://save.cfg"

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


## A fresh game start: the static picks reset like in a new app process.
func _open() -> Node:
	var script: GDScript = load("res://scripts/main.gd")
	script.set("theme_index", 0)
	script.set("throwable_index", 0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main
	for i in 20:
		await process_frame
	return main


func _close(main: Node) -> void:
	main.queue_free()
	for i in 5:
		await process_frame


func _index_of(list: Array, id: String) -> int:
	for i in list.size():
		if list[i]["id"] == id:
			return i
	return -1


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var maps := Themes.all()
	var things := Throwables.all()
	var map_id := String(maps[3]["id"])
	var thr_id := String(things[2]["id"])
	var locked_map := String(maps[5]["id"])
	var locked_thr := String(things[4]["id"])
	# A save that owns one paid map and one paid throwable
	var cf := ConfigFile.new()
	cf.set_value("maps", "owned", [map_id])
	cf.set_value("gold", "owned", [thr_id])
	cf.set_value("gold", "coins", 0)
	# 600 PERFECTs with the paid throwable (mastery 3): it must wear that level's look again
	cf.set_value("progress", "throwable_perfects", {thr_id: 3500})
	cf.save(SAVE)

	# 1. Pick them the way a player does: the menu arrows for the throwable, PLAY on the map card
	var main := await _open()
	main.call("_change_throwable", _index_of(things, thr_id) - int(main.get("throwable_index")))
	# Closed right after picking the throwable, before any run
	await _close(main)
	main = await _open()
	_check(String(main.get("thr")["id"]) == thr_id, "throwable picked with the arrows is kept without playing")
	main.call("_change_theme", _index_of(maps, map_id) - int(main.get("theme_index")))
	main.set("map_selected", main.get("theme_index"))
	main.call("_save")
	await _close(main)
	main = await _open()
	_check(String(main.get("theme_cfg")["id"]) == map_id, "picked map is still picked after reopening (%s)" % main.get("theme_cfg")["id"])
	_check(String(main.get("thr")["id"]) == thr_id, "picked throwable is still picked after reopening (%s)" % main.get("thr")["id"])
	var art := String((main.get("stone") as Node).get("art_id"))
	_check(art == Mastery.art_id(thr_id, Mastery.level(3500)) and art != thr_id, "stone wears its own mastery look (%s)" % art)

	# 2. Browsing to a locked throwable and closing the game keeps the last owned pick
	main.call("_change_throwable", _index_of(things, locked_thr) - int(main.get("throwable_index")))
	await _close(main)
	main = await _open()
	_check(String(main.get("thr")["id"]) == thr_id, "a locked throwable that was only looked at is not kept")
	await _close(main)

	# 3. A saved pick that is no longer open falls back to the defaults
	cf = ConfigFile.new()
	cf.load(SAVE)
	cf.set_value("maps", "last", locked_map)
	cf.set_value("settings", "throwable", locked_thr)
	cf.save(SAVE)
	main = await _open()
	_check(String(main.get("theme_cfg")["id"]) == String(maps[0]["id"]), "a locked saved map falls back to %s" % maps[0]["id"])
	_check(String(main.get("thr")["id"]) == String(things[0]["id"]), "a locked saved throwable falls back to %s" % things[0]["id"])
	await _close(main)

	print("selection persistence: %s" % ("OK" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails > 0 else 0)
