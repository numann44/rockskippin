extends SceneTree
## Measures how often each scrolling scenery layer repeats during an autoplay run.
## For every layer it unwraps the layer's on-screen drift and logs the time between two
## identical views (one full tile passed). Runs headless at a fixed 60 fps:
##   godot --headless --fixed-fps 60 --path . --script res://tests/parallax_repeat_probe.gd -- --autoplay --theme=1

var main: Node
var frames := 0
var layers: Array = []
var acc := {}
var last_rel := {}
var last_wrap_t := {}
var rows: Array = []
const MAX_FRAMES := 60 * 240


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	seed(7)


func _find_layers() -> void:
	for n in main.find_children("*", "Parallax2D", true, false):
		var p := n as Parallax2D
		if p.repeat_size.x > 0.0:
			layers.append(p)


func _process(_delta: float) -> bool:
	if main.state != main.State.FLYING and frames == 0:
		return false
	if layers.is_empty():
		_find_layers()
		for p in layers:
			acc[p] = 0.0
			last_wrap_t[p] = 0.0
	frames += 1
	var t := frames / 60.0
	var cx: float = main.cam.get_screen_center_position().x
	for p in layers:
		var rs: float = (p as Parallax2D).repeat_size.x
		var rel := fposmod((p as Parallax2D).global_position.x - cx, rs)
		if last_rel.has(p):
			var d: float = last_rel[p] - rel
			if d > rs * 0.5:
				d -= rs
			elif d < -rs * 0.5:
				d += rs
			acc[p] += d
			if acc[p] >= rs:
				acc[p] -= rs
				var period: float = t - float(last_wrap_t[p])
				last_wrap_t[p] = t
				rows.append("%s scale=%.2f t=%.1f skips=%d period=%.2f rush=%s fly=%s" % [main.theme_cfg["id"],
					(p as Parallax2D).scroll_scale.x, t, int(main.skips), period, str(main.rushing), str(main.flying_long)])
		last_rel[p] = rel
	if frames >= MAX_FRAMES or main.state == main.State.SINKING or main.state == main.State.RESULT:
		for r in rows:
			print(r)
		quit()
		return true
	return false
