extends Node2D
## Ghost of the best run (one for the whole game, like the best score).
## While the player plays, the stone's path is recorded (in game time, so slow-motion
## and hitstop line up). When a run beats the best score, its path is saved and replayed
## on the next runs as a faint stone that skips alongside the player.

const StoneScript := preload("res://scripts/stone.gd")
const SAVE_PATH := "user://ghost.cfg"
## Samples per game-time second
const RATE := 30.0
## About 10 minutes of play; longer runs keep only the start
const MAX_SAMPLES := 18000
const SECTION := "best_run"
const ALPHA := 0.42
const TINT := Color(0.8, 0.9, 1.0)
## The ghost skips on a lane a little further out on the lake (higher and smaller),
## so it never hides the real stone when both runs line up
const LANE := Vector2(0, -16)
const LANE_SCALE := 0.82

## Emitted when the ghost touches the liquid (for a faint ripple)
signal skipped(at: Vector2)

# Saved best run
var has_run := false
var thr_id := ""
var _path := PackedVector2Array()
var _marks := PackedInt32Array()
var _sink_at := -1

# Replay
var playing := false
var passed := false
var _t := 0.0
var _next_mark := 0
var _fade := 1.0

# Recording of the current run
var _rec := PackedVector2Array()
var _rec_marks := PackedInt32Array()
var _rec_sink := -1
var _rec_acc := 0.0
var _rec_thr := ""
var _recording := false

## The real stone, so the BEST tag can step aside when both overlap
var player_pos := Vector2(-99999, 0)

var body: Node2D
var tag: Label


func _ready() -> void:
	visible = false


## Loads the saved best run. Returns the throwable id it used ("" if none).
func load_run() -> String:
	var cf := ConfigFile.new()
	has_run = false
	if cf.load(SAVE_PATH) != OK or not cf.has_section(SECTION):
		return ""
	_path = cf.get_value(SECTION, "path", PackedVector2Array())
	_marks = cf.get_value(SECTION, "marks", PackedInt32Array())
	_sink_at = int(cf.get_value(SECTION, "sink", -1))
	thr_id = str(cf.get_value(SECTION, "thr", ""))
	has_run = _path.size() > 2
	return thr_id


## Builds the faint stone. cfg/side/spin are the throwable the best run used.
func setup(cfg: Dictionary, side: Texture2D, spin: Texture2D) -> void:
	body = StoneScript.new()
	body.setup(cfg, side, spin)
	body.spin_speed = 26.0
	body.scale = Vector2(LANE_SCALE, LANE_SCALE)
	add_child(body)
	tag = Label.new()
	tag.text = "BEST"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 26)
	tag.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	tag.add_theme_color_override("font_outline_color", Color(0.17, 0.13, 0.21, 0.6))
	tag.add_theme_constant_override("outline_size", 6)
	tag.size = Vector2(120, 30)
	tag.position = Vector2(-60, -body.display_size * 0.5 * LANE_SCALE - 30)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag)


## Called on the throw: starts the replay (if there is a best run) and a new recording.
func start(start_pos: Vector2, current_thr: String) -> void:
	_rec = PackedVector2Array()
	_rec_marks = PackedInt32Array()
	_rec_sink = -1
	_rec_acc = 0.0
	_rec_thr = current_thr
	_recording = true
	_rec.append(start_pos)
	playing = has_run and body != null
	passed = false
	_t = 0.0
	_next_mark = 0
	_fade = 1.0
	scale = Vector2.ONE
	if playing:
		position = _path[0] + LANE
		_apply_look()
	visible = playing


## Hides the ghost and stops everything (back to the ready screen).
func stop() -> void:
	playing = false
	_recording = false
	visible = false


## Records one frame of the player's stone. Call while the stone is flying or sinking.
func record(delta: float, pos: Vector2) -> void:
	if not _recording or _rec.size() >= MAX_SAMPLES:
		return
	_rec_acc += delta
	while _rec_acc >= 1.0 / RATE and _rec.size() < MAX_SAMPLES:
		_rec_acc -= 1.0 / RATE
		_rec.append(Vector2(snappedf(pos.x, 0.1), snappedf(pos.y, 0.1)))


## The player's stone skipped: mark it in the recording.
func record_skip() -> void:
	if _recording:
		_rec_marks.append(_rec.size())


## The player's stone started sinking.
func record_sink() -> void:
	if _recording and _rec_sink < 0:
		_rec_sink = _rec.size()


## The run ended. If it was a new best, save it as the new ghost.
func finish(new_best: bool) -> void:
	_recording = false
	if not new_best or _rec.size() < 3:
		return
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value(SECTION, "path", _rec)
	cf.set_value(SECTION, "marks", _rec_marks)
	cf.set_value(SECTION, "sink", _rec_sink)
	cf.set_value(SECTION, "thr", _rec_thr)
	cf.save(SAVE_PATH)


## The player beat the best score: the ghost bows out.
func pass_by() -> void:
	if passed:
		return
	passed = true
	if not playing:
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.5, 1.5), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_fade", 0.0, 0.45)
	tw.tween_callback(func():
		playing = false
		visible = false)


func _process(delta: float) -> void:
	if not playing:
		return
	_t += delta
	var f := _t * RATE
	var i := int(f)
	if i >= _path.size() - 1:
		# The best run ended here: fade out under the surface
		_fade = move_toward(_fade, 0.0, delta * 2.0)
		position = _path[_path.size() - 1] + LANE
		_apply_look()
		if _fade <= 0.0:
			playing = false
			visible = false
		return
	var a := _path[i]
	var b := _path[i + 1]
	var p := a.lerp(b, f - float(i))
	var dir := b - a
	position = p + LANE
	if dir.length() > 0.01 and body:
		body.rotation = lerp_angle(body.rotation, dir.angle() * 0.5, minf(1.0, 14.0 * delta))
	while _next_mark < _marks.size() and i >= _marks[_next_mark]:
		_next_mark += 1
		if not passed:
			skipped.emit(Vector2(p.x, LANE.y))
	if _sink_at >= 0 and i >= _sink_at:
		z_index = -1
		if body:
			body.spin_speed = 2.0
		_fade = move_toward(_fade, 0.0, delta * 0.8)
	else:
		z_index = 0
		if body:
			body.spin_speed = 26.0
	_apply_look()


func _apply_look() -> void:
	modulate = Color(TINT, ALPHA * _fade)
	if tag:
		# Hide the tag while the ghost sits right on top of the real stone
		var d := position.distance_to(player_pos + LANE)
		tag.modulate.a = clampf((d - 40.0) / 60.0, 0.0, 1.0) / maxf(ALPHA, 0.01)
