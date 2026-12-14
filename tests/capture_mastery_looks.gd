extends SceneTree
## Screenshots of one throwable's 5 mastery looks: the menu card at every level, the mastery screen at
## level 3 and at MASTER, and the look in a run at every level (a close crop around the stone).
## Needs a window. Never writes the real save.
##   xvfb-run -s "-screen 0 1080x2340x24" godot --path . --rendering-driver opengl3 --resolution 1080x2340 \
##     --script res://tests/capture_mastery_looks.gd -- --out=/tmp/looks --throwable=stone_classic

const Mastery := preload("res://scripts/mastery.gd")

var out_dir := "user://shots"
var tid := "stone_classic"
var main: Node
var frames := 0
var phase := 0
var wait := 0
var lv := 0
var shots := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
		elif a.begins_with("--throwable="):
			tid = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "title")
	root.add_child(main)
	current_scene = main


func _snap(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _set_level(n: int) -> void:
	var pr = main.get("progress")
	pr.throwable_perfects[tid] = 0 if n == 0 else int(Mastery.LEVELS[n - 1]) + 5
	pr.mastery_paid[tid] = n


## A close crop around the stone in the run (2x of its drawn size), saved as PNG
func _snap_stone(name: String) -> void:
	var stone: Node2D = main.get("stone")
	var img := root.get_texture().get_image()
	var p: Vector2 = stone.get_viewport().get_canvas_transform() * (stone.call("drawn_position") as Vector2)
	var half := 170
	var r := Rect2i(int(p.x) - half, int(p.y) - half, half * 2, half * 2).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	img.get_region(r).save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name, " at ", p)


func _process(_delta: float) -> bool:
	frames += 1
	if wait > 0:
		wait -= 1
		return false
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("day_override", "2026-12-07")
			main.set("first_game_done", true)
			var owned: Dictionary = main.get("owned")
			owned[tid] = true
			main.get("missions").auto_opened = "2026-12-07"
			main.set("login_snoozed", true)
			var all: Array = load("res://scripts/throwables.gd").all()
			for i in all.size():
				if all[i]["id"] == tid:
					main.set("throwable_index", i)
					main.set("thr", all[i])
					main.get("stone_name").text = String(all[i]["name"])
			lv = 0
			_set_level(0)
			main.call("_show_screen", "menu")
			main.call("_refresh_lock")
			wait = 30
		1:
			# Menu card at levels 0..5
			_snap("card_%d" % lv)
			lv += 1
			if lv <= 5:
				_set_level(lv)
				main.call("_refresh_mastery_card")
				wait = 5
				return false
			_set_level(3)
			main.call("_open_mastery")
			wait = 30
		2:
			_snap("screen_3")
			_set_level(5)
			main.get("mastery_root").refresh()
			wait = 10
		3:
			_snap("screen_5")
			main.get("mastery_root").closed.emit()
			lv = 0
			wait = 10
		4:
			# A run at level lv: a few shots in flight
			_set_level(lv)
			main.call("_reset")
			main.set("autoplay", true)
			main.set("screen", "play")
			main.call("_show_screen", "play")
			main.call("_throw")
			shots = 0
			wait = 50
		5:
			_snap_stone("run_%d_%d" % [lv, shots])
			if shots == 0:
				_snap("run_%d_full" % lv)
			shots += 1
			if shots < 3:
				wait = 23
				return false
			lv += 1
			if lv <= 5:
				phase = 4
				return false
			return true
	phase += 1
	return false
