extends SceneTree
## Screenshots of the gold features: the game over card with its gold lines (taken mid count and
## at the end) and the menu with a locked throwable (affordable and not yet), then right after buying.
## Needs a window (not --headless) and uses a throwaway save. Run:
##   godot --path . --script res://tests/capture_gold.gd -- --out=/tmp/shots --gold=240 [--new-best]

var out_dir := "user://shots"
var main: Node
var frames := 0
var new_best := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	new_best = "--new-best" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(out_dir)
	for _f in ["user://save.cfg", "user://save.cfg.bak", "user://save.cfg.tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(_f))
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _shot(name: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.9)
	print("saved ", name)


func _process(_delta: float) -> bool:
	frames += 1
	match frames:
		60:
			# Menu on the first locked throwable (Tiny Pebble, affordable with the test gold)
			main.call("_change_throwable", 1)
		100:
			_shot("menu_locked_can_buy")
			main.call("_change_throwable", 5)
		140:
			_shot("menu_locked_not_yet")
			main.call("_change_throwable", -5)
		170:
			main.call("_try_buy")
		176:
			_shot("menu_buying")
		230:
			_shot("menu_bought")
			# A finished run: fake its numbers and open the game over card
			main.set("screen", "play")
			main.call("_show_screen", "play")
			main.set("best_score", 9999 if not new_best else 10)
			main.set("skips", 34)
			main.set("perfects", 20)
			main.set("rush_clears", 1)
			main.set("score", 214)
			main.call("_show_result")
		330:
			_shot("result_counting")
		408:
			_shot("result_coins_a")
		414:
			_shot("result_coins_b")
		460:
			_shot("result_done")
			return true
	return false
