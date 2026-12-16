extends Node2D
## The ghost of your best: a faint stone that only shows up when the best score is a few
## skips away. It skips just ahead of the real stone, the gap shrinking as you close in,
## and bows out when you pass the best score. If you sink first, it fades away.
## The throwable used for the best run is saved per map, so the ghost looks like that map's best run.

const StoneScript := preload("res://scripts/stone.gd")
const SAVE_PATH := "user://ghost.cfg"
const SafeSave := preload("res://scripts/safe_save.gd")
const SECTION := "best_run"
## Show the ghost when the best score is at most this many PERFECT skips away
const SHOW_WITHIN := 3.0
## How far ahead (pixels) the ghost skips for each PERFECT skip still needed
const GAP := 95.0
const ALPHA := 0.5
const TINT := Color(0.8, 0.9, 1.0)
## The ghost skips on a lane a little further out on the lake (higher and smaller)
const LANE := Vector2(0, -16)
const LANE_SCALE := 0.82

## Throwable id of the best run ("" if none saved yet)
var thr_id := ""
## The map whose best run this ghost stands for (set by the game before load_run)
var map_id := "lake_morning"
## True during a run; the ghost can only show while this is set
var active := false
## True once the player passed the best score in this run
var passed := false
## PERFECT skips still needed to beat the best (set by the game every frame)
var skips_left := 99.0
## Where the real stone is (set by the game every frame)
var player_pos := Vector2.ZERO

var body: Node2D
var tag: Label
var _fade := 0.0
var _gap := 0.0
var _run_thr := ""


func _ready() -> void:
	visible = false


## Loads which throwable the best run used. Returns its id ("" if none).
func load_run() -> String:
	var cf := ConfigFile.new()
	thr_id = ""
	if SafeSave.read(SAVE_PATH, cf) == OK:
		thr_id = str(cf.get_value(SECTION, _key(), ""))
		# Before per-map records the one best run belonged to Morning Lake
		if thr_id == "" and map_id == "lake_morning":
			thr_id = str(cf.get_value(SECTION, "thr", ""))
	return thr_id


func _key() -> String:
	return "thr_" + map_id


## Builds the faint stone from a throwable's look. Called again, it only changes the look.
func setup(cfg: Dictionary, side: Texture2D, spin: Texture2D, art := "") -> void:
	if body != null:
		body.setup(cfg, side, spin, art)
		tag.position = Vector2(-60, -body.display_size * 0.5 * LANE_SCALE - 34)
		return
	body = StoneScript.new()
	body.setup(cfg, side, spin, art)
	body.spin_speed = 26.0
	body.scale = Vector2(LANE_SCALE, LANE_SCALE)
	add_child(body)
	tag = Label.new()
	tag.text = "BEST"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 28)
	tag.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	tag.add_theme_color_override("font_outline_color", Color(0.17, 0.13, 0.21, 0.7))
	tag.add_theme_constant_override("outline_size", 7)
	tag.size = Vector2(120, 34)
	tag.position = Vector2(-60, -body.display_size * 0.5 * LANE_SCALE - 34)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag)


## A run starts.
func start(current_thr: String) -> void:
	_run_thr = current_thr
	active = true
	passed = false
	skips_left = 99.0
	_fade = 0.0
	_gap = GAP * SHOW_WITHIN
	scale = Vector2.ONE
	visible = false


## Back to the ready screen: hide at once.
func stop() -> void:
	active = false
	_fade = 0.0
	visible = false


## The run ended. If it was a new best, remember the throwable for the next ghost.
func finish(new_best: bool) -> void:
	active = false
	if not new_best or _run_thr == "":
		return
	var cf := ConfigFile.new()
	SafeSave.read(SAVE_PATH, cf)
	cf.set_value(SECTION, _key(), _run_thr)
	SafeSave.write(SAVE_PATH, cf)


## The player beat the best score: the ghost bows out.
func pass_by() -> void:
	if passed:
		return
	passed = true
	if _fade < 0.05:
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.5, 1.5), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "_fade", 0.0, 0.45)


func _process(delta: float) -> void:
	if body == null:
		return
	if not passed:
		var want := active and skips_left <= SHOW_WITHIN
		_fade = move_toward(_fade, 1.0 if want else 0.0, delta * 3.0)
	visible = _fade > 0.01
	if not visible:
		return
	# Just ahead of the real stone, closer the fewer skips are left
	var target := GAP * clampf(skips_left, 0.0, SHOW_WITHIN)
	_gap = lerpf(_gap, target, minf(1.0, 6.0 * delta))
	position = player_pos + LANE + Vector2(_gap, 0)
	modulate = Color(TINT, ALPHA * _fade)
