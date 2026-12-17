extends SceneTree
## Menu-screen clip for the store trailer: the creature album (a well filled page, a smooth scroll,
## a big card) and the stone mastery screen (stepping through one stone's evolving looks). Godot's
## movie writer at 60 fps. Prints "EV <frame> <what>" so the trailer script can cut. Needs a window.
## Never writes the real save. Run (with an override.cfg that sets the window to 1080x1920):
##   xvfb-run -s "-screen 0 1200x2000x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 \
##     --write-movie /tmp/t/screens.avi --script res://tests/video_trailer_screens.gd -- \
##     [--map=candy_land] [--stone=9]

var main: Node
var frames := 0
var phase := 0
var wait := 0
var map_id := "candy_land"
var stone := 9
var scroll_from := 0.0
var scroll_to := 0.0
var scroll_len := 0
var scroll_t := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_id = a.get_slice("=", 1)
		elif a.begins_with("--stone="):
			stone = int(a.get_slice("=", 1))
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _ev(what: String) -> void:
	print("EV %d %s" % [frames, what])


func _quiet() -> void:
	# No daily gift board, no missions pop-up over the screens we film
	main.dia.login_date = main._today()
	main.set("login_snoozed", true)
	if main.get("login_open"):
		main.call("_close_login")


func _tap_step(n: int) -> void:
	var ms = main.get("mastery_root")
	var stops: Control = ms.get("_stops")
	var r: Rect2 = ms.call("_step_hit", n)
	ms.call("_pick_at", stops.get_global_transform() * r.get_center())


func _process(_delta: float) -> bool:
	frames += 1
	var mus := AudioServer.get_bus_index("Music")
	if mus >= 0:
		AudioServer.set_bus_mute(mus, true)
	_quiet()
	if scroll_t < scroll_len:
		scroll_t += 1
		var k := float(scroll_t) / scroll_len
		k = k * k * (3.0 - 2.0 * k)
		var scr: ScrollContainer = main.get("album_root").get("_scroll")
		scr.scroll_vertical = int(lerpf(scroll_from, scroll_to, k))
	if wait > 0:
		wait -= 1
		return false
	match phase:
		0:
			if frames < 10:
				return false
			main.set("save_disabled", true)
			main.set("first_game_done", true)
			var owned := {}
			var pr = main.get("progress")
			for t in load("res://scripts/throwables.gd").all():
				owned[String(t["id"])] = true
				pr.throwable_perfects[String(t["id"])] = 14200
				pr.mastery_paid[String(t["id"])] = 5
			main.set("owned", owned)
			main.set("gold", 2480)
			main.set("shown_gold", 2480.0)
			main.get("gold_label").text = "2,480"
			var maps := {}
			for m in load("res://scripts/themes.gd").all():
				maps[String(m["id"])] = true
			main.set("owned_maps", maps)
			# A player who found most of this map: every creature but a few, no NEW marks
			var album = main.get("album")
			album.seen = {}
			var i := 0
			for e in album.of_map(map_id):
				if album.has_art(String(e["id"])) and i % 6 != 5:
					album.seen[e["id"]] = 1 + (i * 7) % 23
				i += 1
			if "fresh" in album:
				album.fresh = {}
			main.call("_show_screen", "menu")
			wait = 40
		1:
			main.call("_open_album")
			main.get("album_root").call("open", map_id)
			_ev("album_open")
			wait = 50
		2:
			var scr: ScrollContainer = main.get("album_root").get("_scroll")
			scroll_from = scr.scroll_vertical
			scroll_to = minf(scroll_from + 1500.0, scr.get_v_scroll_bar().max_value)
			scroll_len = 150
			scroll_t = 0
			_ev("album_scroll")
			wait = 170
		3:
			var album = main.get("album")
			var pick: Dictionary = {}
			for e in album.of_map(map_id):
				if album.seen.has(e["id"]) and String(e.get("tier", "")) == "legendary":
					pick = e
			if pick.is_empty():
				for e in album.of_map(map_id):
					if album.seen.has(e["id"]) and String(e.get("tier", "")) == "epic":
						pick = e
			if not pick.is_empty():
				main.get("album_root").call("_open_big", pick)
				_ev("album_big " + String(pick["id"]))
			wait = 100
		4:
			main.get("album_root").get("_big").visible = false
			main.get("album_root").closed.emit()
			wait = 30
		5:
			main.call("_open_mastery")
			main.get("mastery_root").call("open", stone)
			_ev("mastery_open")
			_tap_step(0)
			wait = 40
		6:
			_tap_step(1)
			_ev("step 1")
			wait = 32
		7:
			_tap_step(2)
			_ev("step 2")
			wait = 32
		8:
			_tap_step(3)
			_ev("step 3")
			wait = 32
		9:
			_tap_step(4)
			_ev("step 4")
			wait = 32
		10:
			_tap_step(5)
			_ev("step 5 master")
			wait = 80
		11:
			_ev("end")
			quit()
	phase += 1
	return false
