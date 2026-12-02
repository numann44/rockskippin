extends Node
## Adaptive background music.
##
## The tune is three layers of the same loop (same length, played in sync):
##   audio/music/<name>_calm.ogg    tonal part (chords, melody): always on during a run, quietly on the menu
##   audio/music/<name>_groove.ogg  drums / percussion: joins at level 1
##   audio/music/<name>_full.ogg    the rest (attacks, air): joins at level 2
## Every throwable shares the game's tune, SHARED ("Pocket Pier", split into layers by
## harmonic/percussive separation). A throwable can get its own tune later by adding
## audio/music/<throwable id>_{calm,groove,full}.ogg.
## Levels: 0 calm, 1 groove, 2 full. The music bus low-pass opens with the level and closes a bit
## while the stone is heavy. The music is never synced to the skips: only its intensity follows play.
## Purely presentational: nothing here touches gameplay timing.

const LAYERS := ["calm", "groove", "full"]
const SHARED := "pocket_pier"
## Volume (dB) of each layer at each level: rows = level, columns = layer
const MIX := [
	[0.0, -60.0, -60.0],
	[0.0, -1.0, -60.0],
	[0.0, 0.0, 0.0],
]
## Low-pass cutoff (Hz) per level, and while the stone is heavy
const CUTOFF := [1900.0, 6000.0, 20000.0]
const CUTOFF_HEAVY := 1300.0
const RUN_DB := -6.0
const MENU_DB := -13.0
const RESULT_DB := -15.0
## How fast layer volumes and the filter move (per second, in dB and as a smoothing rate)
const FADE_DB_PER_S := 45.0
const FILTER_RATE := 4.0

var player: AudioStreamPlayer
var sync: AudioStreamSynchronized
var bus_idx := -1
var lowpass: AudioEffectLowPassFilter
var tid := ""
## Name of the tune now loaded (a throwable id or SHARED)
var tune := ""
var level := 0
var heavy := false
## "menu", "run", "sink" or "result"
var mode := "menu"
var layer_db := [-60.0, -60.0, -60.0]
var cutoff := 1900.0
var master_db := MENU_DB
var target_master_db := MENU_DB
var sink_t := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus_idx = AudioServer.get_bus_index("Music")
	if bus_idx < 0:
		bus_idx = AudioServer.bus_count
		AudioServer.add_bus(bus_idx)
		AudioServer.set_bus_name(bus_idx, "Music")
		AudioServer.set_bus_send(bus_idx, "Master")
		lowpass = AudioEffectLowPassFilter.new()
		lowpass.cutoff_hz = cutoff
		AudioServer.add_bus_effect(bus_idx, lowpass)
	else:
		lowpass = AudioServer.get_bus_effect(bus_idx, 0) as AudioEffectLowPassFilter
	player = AudioStreamPlayer.new()
	player.bus = "Music"
	player.volume_db = master_db
	add_child(player)


## True when this throwable has its music files
static func has_music(id: String) -> bool:
	return ResourceLoader.exists("res://audio/music/%s_calm.ogg" % id)


## Switches to a throwable's tune (keeps playing if it is already the one)
func set_throwable(id: String) -> void:
	if id == tid and player.playing:
		return
	tid = id
	var use := id if has_music(id) else SHARED
	if not has_music(use):
		player.stop()
		return
	if use == tune and player.playing:
		# Same tune for this throwable: keep it playing without a restart
		return
	tune = use
	sync = AudioStreamSynchronized.new()
	sync.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var path := "res://audio/music/%s_%s.ogg" % [use, LAYERS[i]]
		var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		sync.set_sync_stream(i, s)
		sync.set_sync_stream_volume(i, layer_db[i])
	player.stream = sync
	player.pitch_scale = 1.0
	player.play()


func menu() -> void:
	mode = "menu"
	level = 0
	heavy = false
	target_master_db = MENU_DB
	player.pitch_scale = 1.0
	if not player.playing and sync != null:
		player.play()


## A run starts: calm layer, a bit louder than on the menu
func run_start() -> void:
	mode = "run"
	level = 0
	heavy = false
	sink_t = -1.0
	target_master_db = RUN_DB
	player.pitch_scale = 1.0
	if not player.playing and sync != null:
		player.play()


## A PERFECT with this streak: the level only ever rises here (3 in a row = groove, 6 = full)
func on_perfect(streak: int) -> void:
	if mode != "run":
		return
	var want := 2 if streak >= 6 else (1 if streak >= 3 else 0)
	level = maxi(level, want)


## An EARLY / LATE tap: drop one level, softly
func on_slip() -> void:
	if mode != "run":
		return
	level = maxi(0, level - 1)


## Full intensity while something big happens (RUSH, long flight)
func boost(on: bool) -> void:
	if on and mode == "run":
		level = 2


func set_heavy(on: bool) -> void:
	heavy = on


## The stone sinks: the music slows down and dips like a toy running out of battery
func sink() -> void:
	if mode != "run":
		return
	mode = "sink"
	sink_t = 0.0


## Game over screen: back to a quiet calm loop
func result() -> void:
	mode = "result"
	level = 0
	heavy = false
	target_master_db = RESULT_DB
	player.pitch_scale = 1.0
	master_db = -40.0
	player.volume_db = master_db
	if sync != null:
		player.stop()
		player.play()


func _process(delta: float) -> void:
	# Real time, so slow-motion moments do not slow the fades
	var dt := delta / maxf(Engine.time_scale, 0.001)
	if mode == "sink":
		sink_t += dt
		var k := clampf(sink_t / 1.1, 0.0, 1.0)
		player.pitch_scale = lerpf(1.0, 0.45, k * k * (3.0 - 2.0 * k))
		target_master_db = lerpf(RUN_DB, -50.0, k)
	master_db = move_toward(master_db, target_master_db, 30.0 * dt)
	player.volume_db = master_db
	var row: Array = MIX[level]
	for i in LAYERS.size():
		var target := float(row[i])
		# A layer that comes in starts from a soft but audible level, so it does not lag behind
		if target > layer_db[i] and layer_db[i] < -24.0:
			layer_db[i] = -24.0
		# Fading in is a little slower than fading out, so a layer swells in musically
		var rate := FADE_DB_PER_S * (0.6 if target > layer_db[i] else 1.0)
		layer_db[i] = move_toward(layer_db[i], target, rate * dt)
		if sync != null:
			sync.set_sync_stream_volume(i, layer_db[i])
	var want_cut: float = CUTOFF[level]
	if heavy:
		want_cut = minf(want_cut, CUTOFF_HEAVY)
	# Move the filter on a log scale so it sounds even
	cutoff = exp(lerpf(log(cutoff), log(want_cut), 1.0 - exp(-FILTER_RATE * dt)))
	if lowpass != null:
		lowpass.cutoff_hz = cutoff
