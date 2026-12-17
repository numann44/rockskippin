extends SceneTree
## Checks the sound files and the menu and reward sounds:
##   godot --headless --path . -s tests/sfx_check.gd
## Every throwable has its 4 stone sounds and a sink sound, every SFX key has a short mono sound that
## is neither silent nor clipped, and the keys played in the scripts all exist.

const Throwables := preload("res://scripts/throwables.gd")

var fails := 0
var checked := 0


func _process(_delta: float) -> bool:
	var sfx: Dictionary = load("res://scripts/main.gd").get_script_constant_map().get("SFX", {})
	_check(not sfx.is_empty(), "main.gd has no SFX")
	for t in Throwables.all():
		for k in ["launch", "normal", "perfect", "perfect_chain"]:
			_sound("res://audio/stones/%s_%s.wav" % [t["id"], k], 0.6)
		_sound("res://audio/throwables/%s_sink.wav" % t["id"], 2.0)
	for k in sfx:
		_sound(sfx[k].resource_path, 2.0)
	var used := RegEx.create_from_string("_play\\(\"(\\w+)\"")
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"):
			for m in used.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
				_check(sfx.has(m.get_string(1)), "%s plays \"%s\", which is not in SFX" % [f, m.get_string(1)])
	print("sfx_check: %d sounds, %s" % [checked, "OK" if fails == 0 else "%d FAILED" % fails])
	quit(1 if fails else 0)
	return true


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


## The imported sound must load; the level is read from the source WAV (the import is compressed)
func _sound(path: String, max_len: float) -> void:
	checked += 1
	if not ResourceLoader.exists(path) or not load(path) is AudioStreamWAV:
		_check(false, path + " is missing")
		return
	var s := AudioStreamWAV.load_from_file(path)
	_check(s.get_length() > 0.04 and s.get_length() <= max_len, "%s lasts %.2f s" % [path, s.get_length()])
	_check(not s.stereo and s.format == AudioStreamWAV.FORMAT_16_BITS, path + " is not mono 16-bit")
	var peak := 0
	for i in range(0, s.data.size() - 1, 2):
		peak = maxi(peak, absi(s.data.decode_s16(i)))
	_check(peak > 1600 and peak < 32767, "%s peaks at %.1f dB" % [path, linear_to_db(maxi(peak, 1) / 32767.0)])
