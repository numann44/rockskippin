extends SceneTree
## Startup / first-run hitch probe: launches the game like a player (menu first, unless
## --autoplay), presses PLAY after --menu-frames, throws with autoplay, and logs every slow frame
## from the very first one, with how much of it was scripts, rendering and art loading.
## Needs a window (not --headless) to measure rendering:
##   xvfb-run -s "-screen 0 1080x1920x24" godot --path . --script res://tests/startup_probe.gd -- --frames=900
## Options: --menu-frames=N (default 120), --slow=MS (default 33), --theme=N, --throwable=N

## Loaded untyped so the probe also runs on older code without the trace (before/after numbers)
var Art: Script = load("res://scripts/art.gd")
var _no_log: Array = []

var main: Node
var frames := 0
var max_frames := 900
var menu_frames := 120
var slow_ms := 33.0
var last_us := 0
var start_us := 0
var boot_ms := 0.0
var times: Array[float] = []
var slow: Array = []
var pressed_at := -1
var t_first: Node
var t_last: Node
var first_frame_ms := 0.0
var play_window: Array[float] = []
var collect := false
var mark := "--mark" in OS.get_cmdline_user_args()
var last_tex := 0.0
var added: Array = []
var proc_ms: Array[float] = []
var script_ms: Array[float] = []
var added_prev: Array = []
var last_objs := 0.0
## Draw kinds (node class + material) seen so far, to name what a slow frame drew for the first time
var seen_sigs := {}
var new_sigs: Array = []
## "size/outline" -> {chars}
var combos := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):
			max_frames = int(a.get_slice("=", 1))
		elif a.begins_with("--menu-frames="):
			menu_frames = int(a.get_slice("=", 1))
		elif a.begins_with("--slow="):
			slow_ms = float(a.get_slice("=", 1))
	Art.set("trace", true)
	collect = "--collect-labels" in OS.get_cmdline_user_args()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	start_us = Time.get_ticks_usec()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	boot_ms = (Time.get_ticks_usec() - start_us) / 1000.0
	var TN = load("res://tests/perf_timer_node.gd")
	t_first = TN.new()
	t_first.process_priority = -100000
	t_last = TN.new()
	t_last.first = false
	t_last.other = t_first
	t_last.process_priority = 100000
	root.add_child(t_first)
	root.add_child(t_last)
	node_added.connect(func(n: Node) -> void:
		var d := n.get_class()
		var t = n.get("texture")
		if t is Texture2D and (t as Texture2D).resource_path != "":
			d += ":" + (t as Texture2D).resource_path.get_file()
		elif n is Label:
			d += ":'" + (n as Label).text + "'"
		added.append(d))
	print("STARTUP boot_ms=%.0f (script + scene build before the first frame) loads=%d load_ms=%.0f" % [
		boot_ms, _log().size(), _sum(_log())])
	_print_loads(_log(), 8)
	_log().clear()


func _sum(log: Array) -> float:
	var s := 0.0
	for e in log:
		s += float(e[1])
	return s


func _print_loads(log: Array, n: int) -> void:
	var l := log.duplicate()
	l.sort_custom(func(a, b): return a[1] > b[1])
	for e in l.slice(0, n):
		print("    load %-40s %.1f ms" % [e[0], e[1]])


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if last_us > 0:
		var ms := (now - last_us) / 1000.0
		if frames == 1:
			first_frame_ms = ms
		times.append(ms)
		if pressed_at >= 0 and frames > pressed_at + 60:
			proc_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			script_ms.append(t_last.last_us / 1000.0)
		if pressed_at >= 0 and frames - pressed_at <= 240:
			play_window.append(ms)
		if ms > slow_ms:
			var scr: float = t_last.last_us / 1000.0 if t_last.get("last_us") != null else 0.0
			var rcpu := RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
			var tex_d := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0 - last_tex
			var obj_d := Performance.get_monitor(Performance.OBJECT_COUNT) - last_objs
			slow.append("        tex_mem %+.1f MB, objects %+d, process %.0f ms, physics %.0f ms, nav %.0f" % [tex_d, obj_d,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0])
			slow.append("f%-4d %6.0f ms  t=%5.2fs screen=%s state=%s scripts=%.0f ms render_cpu=%.0f ms art_loads=%d (%.0f ms)%s" % [
				frames, ms, (now - start_us) / 1e6, str(main.get("screen")), str(main.get("state")), scr, rcpu,
				_log().size(), _sum(_log()), "  <- PLAY pressed" if frames == pressed_at + 1 else ""])
			if not added_prev.is_empty():
				slow.append("        added: " + ", ".join(added_prev.slice(0, 10)))
			for sg in new_sigs.slice(0, 8):
				slow.append("        new draw kind (prev frame): " + sg)
			if not _log().is_empty():
				var l := _log().duplicate()
				l.sort_custom(func(a, b): return a[1] > b[1])
				for e in l.slice(0, 4):
					slow.append("        load %s %.1f ms" % [e[0], e[1]])
	for e in _log():
		print("TRACE f%d %s %.1f ms" % [frames, e[0], e[1]])
	_log().clear()
	last_tex = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	last_objs = Performance.get_monitor(Performance.OBJECT_COUNT)
	last_us = now
	frames += 1
	if mark:
		print("@@FRAME %d %.4f" % [frames, Time.get_unix_time_from_system()])
	if collect:
		_collect(root)
	if frames in [100, 600, 1500, 2500] and "--overdraw" in OS.get_cmdline_user_args():
		_overdraw()
	if frames == 3 and "--touch" in OS.get_cmdline_user_args():
		_touch()
	if frames == menu_frames and str(main.get("screen")) != "play":
		pressed_at = frames
		var t0 := Time.get_ticks_usec()
		main._press(main.btn_play)
		main._play("throw", 1.3, -6.0)
		main._show_screen("play")
		print("STARTUP PLAY call (scripts) %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	if frames == menu_frames + 40:
		main.autoplay = true
		var t1 := Time.get_ticks_usec()
		main._throw()
		print("STARTUP first throw call (scripts) %.1f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
	new_sigs.clear()
	_sigs(root, null)
	added_prev = added.duplicate()
	added.clear()
	if frames >= max_frames:
		var s := times.duplicate()
		s.sort()
		var pw := play_window.duplicate()
		pw.sort()
		print("STARTUP first_frame_ms=%.0f frames=%d p50=%.1f p95=%.1f p99=%.1f max=%.0f slow(>%.0f ms)=%d" % [
			first_frame_ms, s.size(), s[s.size() / 2], s[int(s.size() * 0.95)], s[int(s.size() * 0.99)], s[-1], slow_ms,
			slow.filter(func(x): return String(x).begins_with("f")).size()])
		if not pw.is_empty():
			print("STARTUP first 4 s after PLAY: max=%.0f ms p95=%.1f" % [pw[-1], pw[int(pw.size() * 0.95)]])
		print("STARTUP tex_mb=%.1f static_mb=%.1f" % [Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
		for h in slow.slice(0, 60):
			print("SLOW ", h)
		var keys := combos.keys()
		keys.sort()
		for k in keys:
			var cs: Array = combos[k].keys()
			cs.sort()
			print("COMBO %s %s" % [k, "".join(cs)])
		quit()
		return true
	return false


func _collect(n: Node) -> void:
	if n is Label and (n as Label).is_visible_in_tree() and (n as Label).text != "":
		var l := n as Label
		var k := "%d/%d" % [l.get_theme_font_size("font_size"), l.get_theme_constant("outline_size")]
		if not combos.has(k):
			combos[k] = {}
		for c in l.get_text().to_upper() if false else l.text:
			combos[k][c] = true
	for c in n.get_children():
		_collect(c)


func _mat_sig(m: Material) -> String:
	if m == null:
		return "-"
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		return "shader:" + (sh.resource_path.get_file() if sh and sh.resource_path != "" else (sh.code.substr(0, 40).replace("\n", " ") if sh else "?"))
	if m is CanvasItemMaterial:
		var c := m as CanvasItemMaterial
		return "cim(blend=%d anim=%s)" % [c.blend_mode, c.particles_animation]
	return m.get_class()


func _sigs(n: Node, inherited: Material) -> void:
	if n is CanvasItem:
		var ci := n as CanvasItem
		if not ci.visible:
			return
		var m := ci.material
		var eff := m if m != null else (inherited if ci.use_parent_material else null)
		var sg := "%s %s" % [ci.get_class(), _mat_sig(eff)]
		if ci is CPUParticles2D:
			sg += " emitting=%s" % (ci as CPUParticles2D).emitting
		if not seen_sigs.has(sg):
			seen_sigs[sg] = true
			new_sigs.append(sg + "  (" + str(ci.get_path()).get_file() + ")")
		for c in n.get_children():
			_sigs(c, eff)
		return
	for c in n.get_children():
		_sigs(c, inherited)


func _touch() -> void:
	var texs := {}
	for t in (Art.get("_held") as Dictionary).values():
		texs[t] = true
	var stack: Array = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var l = n.get("texs")
		if l is Array:
			for t in l:
				texs[t] = true
		stack.append_array(n.get_children())
	var layer := CanvasLayer.new()
	layer.layer = -128
	root.add_child(layer)
	var i := 0
	for t in texs:
		var s := Sprite2D.new()
		s.texture = t
		s.centered = false
		s.position = Vector2(540 + (i % 20) * 3, 960 + (i / 20) * 3)
		s.scale = Vector2.ONE * 2.0 / maxf(1.0, float((t as Texture2D).get_width()))
		s.modulate = Color(1, 1, 1, 0.02)
		layer.add_child(s)
		i += 1
	print("STARTUP touched %d textures" % i)
	get_tree_timer_free(layer)


func get_tree_timer_free(n: Node) -> void:
	create_timer(0.1).timeout.connect(n.queue_free)


## Sum of the on-screen area of every visible drawn item, in screens (a rough overdraw count)
func _overdraw() -> void:
	var vr := root.get_visible_rect()
	var total := 0.0
	var rows: Array = []
	var stack: Array = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
			continue
		if n is CanvasLayer and not (n as CanvasLayer).visible:
			continue
		var r := Rect2()
		var has := false
		if n is Sprite2D or n is TextureRect or n is ColorRect or n is NinePatchRect or n is Polygon2D:
			var ci := n as CanvasItem
			var lr: Rect2
			if n is Sprite2D:
				lr = (n as Sprite2D).get_rect()
			elif n is Control:
				lr = Rect2(Vector2.ZERO, (n as Control).size)
			else:
				lr = Rect2()
			var xf := ci.get_global_transform_with_canvas()
			r = (xf * lr).intersection(vr)
			has = true
		if has and r.get_area() > 0.0:
			var share := r.get_area() / vr.get_area()
			total += share
			if share > 0.05:
				var nm := str(n.name)
				var t = n.get("texture")
				if t is Texture2D and t.resource_path != "":
					nm = t.resource_path.get_file()
				var m := (n as CanvasItem).material
				rows.append("%5.2f %s %s%s" % [share, n.get_class(), nm, " [shader]" if m is ShaderMaterial else ""])
		stack.append_array(n.get_children())
	rows.sort()
	rows.reverse()
	print("OVERDRAW f%d screen=%s total=%.2f screens" % [frames, str(main.get("screen")), total])
	for r in rows.slice(0, 25):
		print("    ", r)


func _log() -> Array:
	var l = Art.get("trace_log")
	return l if l is Array else _no_log
