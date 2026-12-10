extends Control
## First-time guide: a soft spotlight on one thing of the screen (a button, the gold counter, a card)
## with one big word and one short line next to it, in the same free lettering as the in-run PERFECT
## word (no boxes, no panels). Steps come in small stages (see main.gd GUIDE_STAGES); a tap moves to
## the next step and a stage ends by itself after its last step. Each stage is shown once ever (saved).
##
## Drawn by code only: the dimmed screen is a shader with a rounded hole around the target.

signal finished(stage: String)

const DIM := 0.8
## Padding around the target inside the spotlight, and its corner radius
const PAD := 26.0
const RADIUS := 60.0
const FADE := 0.22
## A step waits this long before a tap can move on (so a tap meant for the menu is not lost on it)
const TAP_GUARD := 0.45

const SHADER := """
shader_type canvas_item;
uniform vec2 box_pos;
uniform vec2 box_size;
uniform vec2 rect_size;
uniform float radius = 60.0;
uniform float dim = 0.8;
// A soft darker patch behind the words (no edge, like a shadow) so they read over busy screens
uniform vec2 text_c;
uniform vec2 text_r = vec2(1.0, 1.0);
float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = UV * rect_size;
	float d = rbox(p - (box_pos + box_size * 0.5), box_size * 0.5, radius);
	float hole = smoothstep(-2.0, 22.0, d);
	// Strong enough in its middle that nothing behind the words shows through
	float t = 1.0 - smoothstep(0.72, 1.0, length((p - text_c) / text_r));
	float a = hole * mix(dim, 0.95, t);
	COLOR = vec4(0.07, 0.05, 0.12, a * COLOR.a);
}
"""

## Set by main.gd: makes a label in the game's style (font, outline)
var make_label: Callable
var stage := ""
var steps: Array = []
var index := -1
var active := false

var shade: ColorRect
var mat: ShaderMaterial
var word: Label
var line: Label
var shown_at := 0.0
var box := Rect2()
var target: Control
var pulse_t := 0.0
## Where the words go (center y in this overlay), one fixed calm spot for every step so the words never
## sit on top of other buttons; < 0 places them next to the spotlight instead
var words_y := -1.0


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("radius", RADIUS)
	mat.set_shader_parameter("dim", DIM)
	shade.material = mat
	add_child(shade)
	word = make_label.call(96, Color("#ffd166"))
	add_child(word)
	line = make_label.call(46, Color.WHITE)
	add_child(line)


## steps: [{"target": Control, "word": String, "line": String}, ...]
func start(stage_id: String, list: Array) -> void:
	stage = stage_id
	steps = list.filter(func(s: Dictionary) -> bool: return s["target"] != null and (s["target"] as Control).is_visible_in_tree())
	if steps.is_empty():
		finished.emit(stage)
		return
	active = true
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE)
	index = -1
	next()


## A tap: the next step, or the end of the stage
func tap() -> void:
	if not active or _now() - shown_at < TAP_GUARD:
		return
	next()


func next() -> void:
	if target:
		target.scale = Vector2.ONE
	index += 1
	if index >= steps.size():
		_end()
		return
	var s: Dictionary = steps[index]
	target = s["target"]
	target.scale = Vector2.ONE
	shown_at = _now()
	word.text = String(s["word"])
	line.text = String(s.get("line", ""))
	_place()
	# The words pop in like an in-run callout
	for l: Label in [word, line]:
		l.scale = Vector2(0.5, 0.5)
		l.modulate.a = 0.0
		var tw: Tween = l.create_tween().set_parallel(true)
		tw.tween_property(l, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.06 if l == line else 0.0)
		tw.tween_property(l, "modulate:a", 1.0, 0.15).set_delay(0.06 if l == line else 0.0)


func _end() -> void:
	active = false
	target = null
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, FADE)
	tw.tween_callback(func() -> void: visible = false)
	finished.emit(stage)


## The target's rect in this overlay's space (both live under the same canvas)
func _target_rect() -> Rect2:
	var r := target.get_global_rect()
	var extra: Variant = steps[index].get("with")
	if extra is Array:
		for c in extra:
			if c is Control and (c as Control).is_visible_in_tree():
				r = r.merge((c as Control).get_global_rect())
	return Rect2(r.position - global_position, r.size).grow(PAD)


func _place() -> void:
	box = _target_rect()
	mat.set_shader_parameter("box_pos", box.position)
	mat.set_shader_parameter("box_size", box.size)
	mat.set_shader_parameter("rect_size", size)
	# Words above the spotlight when it sits in the lower half, below it otherwise
	var w := size.x - 80.0
	# The side of the spotlight with more room
	var below := size.y - box.end.y > box.position.y
	var wh := 120.0
	var lh := 64.0
	var y := box.end.y + 40.0 if below else box.position.y - 40.0 - wh - lh
	if words_y >= 0.0:
		y = words_y - (wh + lh) / 2.0
	y = clampf(y, 40.0, size.y - wh - lh - 40.0)
	var tw := maxf(word.get_combined_minimum_size().x, line.get_combined_minimum_size().x)
	mat.set_shader_parameter("text_c", Vector2(size.x / 2.0, y + (wh + lh) / 2.0))
	mat.set_shader_parameter("text_r", Vector2(tw / 2.0 + 230.0, (wh + lh) / 2.0 + 85.0))
	for pair in [[word, y, wh], [line, y + wh - 10.0, lh]]:
		var l: Label = pair[0]
		l.position = Vector2(40.0, pair[1])
		l.size = Vector2(w, pair[2])
		l.pivot_offset = l.size / 2.0


## Takes every touch while a stage runs (the screens below read input in _input too, and this
## overlay sits above them, so it sees the touch first): a press moves on, nothing reaches the screen
func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton or event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed and (event as InputEventScreenTouch).index == 0:
			tap()


func _process(delta: float) -> void:
	if not active or target == null or bool(steps[index].get("still", false)):
		return
	# A gentle pulse on the target (the spotlight itself stays put)
	pulse_t += delta
	var k := 1.0 + 0.045 * sin(pulse_t * 5.0)
	if target.pivot_offset == Vector2.ZERO:
		target.pivot_offset = target.size / 2.0
	target.scale = Vector2(k, k)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
