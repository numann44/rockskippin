extends SceneTree
## Performance probe: runs an autoplay game and logs frame times, hitches, texture memory,
## draw calls and node counts. Needs a window (not --headless) to measure rendering:
##   godot --path . --script res://tests/perf_probe.gd -- --autoplay --theme=1 --frames=1500

var main: Node
var frames := 0
var max_frames := 1500
var last_us := 0
var times: Array[float] = []
var hitches: Array = []
var peak_tex := 0.0
var peak_draw := 0
var peak_nodes := 0
var start_us := 0
var t_first: Node
var t_last: Node
var proc_sum := 0.0
var proc_max := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frames="):
			max_frames = int(a.get_slice("=", 1))
	start_us = Time.get_ticks_usec()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	print("PROBE startup_ms=%.0f tex_mb=%.1f static_mb=%.1f" % [
		(Time.get_ticks_usec() - start_us) / 1000.0, _tex_mb(), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
	seed(7)
	var TN = load("res://tests/perf_timer_node.gd")
	t_first = TN.new()
	t_first.process_priority = -100000
	t_last = TN.new()
	t_last.first = false
	t_last.other = t_first
	t_last.process_priority = 100000
	root.add_child(t_first)
	root.add_child(t_last)


func _tex_mb() -> float:
	return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if last_us > 0:
		var ms := (now - last_us) / 1000.0
		if frames > 5:
			times.append(ms)
			if ms > 40.0:
				hitches.append("f%d %.0fms state=%s" % [frames, ms, str(main.get("state"))])
	last_us = now
	frames += 1
	var pt := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if frames > 5:
		proc_sum += pt
		proc_max = maxf(proc_max, pt)
	if frames == 2:
		for a in OS.get_cmdline_user_args():
			if a == "--hide-sky":
				main.sky.visible = false
			elif a == "--hide-layers":
				for l in main.theme_layers:
					l.visible = false
			elif a == "--plain-water":
				main.water.material = null
			elif a == "--hide-water":
				main.water.visible = false
			elif a == "--hide-biome":
				main.biome.visible = false
			elif a.begins_with("--noproc="):
				var n = main.get(a.get_slice("=", 1))
				n.set_process(false)
			elif a == "--hide-hud":
				for c in main.get_children():
					if c is CanvasLayer and c.layer > 0:
						c.visible = false
	peak_tex = maxf(peak_tex, _tex_mb())
	peak_draw = maxi(peak_draw, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	peak_nodes = maxi(peak_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if frames % 300 == 0:
		print("PROBE f=%d tex_mb=%.1f vid_mb=%.1f static_mb=%.1f draws=%d items=%d nodes=%d" % [frames, _tex_mb(),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	if frames == 600 and "--dump-tex" in OS.get_cmdline_user_args():
		_dump_cached("res://art")
	if frames >= max_frames:
		var s := times.duplicate()
		s.sort()
		var avg := 0.0
		for t in s:
			avg += t
		avg /= maxf(1.0, s.size())
		print("PROBE done avg_ms=%.2f p50=%.2f p95=%.2f p99=%.2f max=%.1f peak_tex_mb=%.1f peak_draws=%d peak_nodes=%d hitches=%d" % [
			avg, s[s.size() / 2], s[int(s.size() * 0.95)], s[int(s.size() * 0.99)], s[-1], peak_tex, peak_draw, peak_nodes, hitches.size()])
		print("PROBE scripts avg_ms=%.3f worst_ms=%.1f" % [t_last.sum_us / maxf(1.0, t_last.n) / 1000.0, t_last.worst_us / 1000.0])
		for h in hitches.slice(0, 25):
			print("PROBE hitch ", h)
		quit()
		return true
	return false


func _dump_cached(path: String) -> void:
	var d := DirAccess.open(path)
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		var p := path.path_join(f)
		if d.current_is_dir():
			_dump_cached(p)
		elif f.ends_with(".png") and ResourceLoader.has_cached(p):
			var t := ResourceLoader.load(p) as Texture2D
			print("TEX %.2fMB %dx%d %s" % [t.get_width() * t.get_height() * 4 / 1048576.0, t.get_width(), t.get_height(), p])
		f = d.get_next()
