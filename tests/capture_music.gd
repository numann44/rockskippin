extends SceneTree
## Records a short run to hear the adaptive music: a PERFECT streak (calm -> groove -> full),
## one slip (drops a level), more PERFECTs, then no more taps (the stone sinks) and the result.
## Needs a window (not --headless). Run with the movie writer to keep the sound:
##   godot --path . --resolution 540x960 --write-movie /tmp/m.avi --script res://tests/capture_music.gd -- --autoplay --throwable=N

var main: Node
var frames := 0
var result_frames := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main


func _process(_delta: float) -> bool:
	frames += 1
	var sk: int = main.skips
	main.autoplay_early = sk == 9
	if sk >= 16:
		main.autoplay = false
	if frames % 30 == 0:
		var m: Node = main.music
		print("t=%.1f skips=%d combo=%d level=%d mode=%s db=%s cutoff=%d pitch=%.2f" % [frames / 60.0, sk, main.combo, m.level, m.mode, str(m.layer_db.map(func(v): return int(v))), int(m.cutoff), m.player.pitch_scale])
	if main.state == main.State.RESULT:
		result_frames += 1
	return result_frames > 150 or frames > 60 * 40
