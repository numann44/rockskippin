extends CanvasLayer
## Shader warm-up (2026-12-18, smooth start on weak phones).
##
## The Compatibility renderer (OpenGL ES, used on Android) compiles each shader variant the first
## time something draws with it. On a fresh install that happened in the middle of play: pressing
## PLAY (the stone's underwater shader), the first throw, the first skip splashes, the first RUSH...
## each one a visible hitch (measured 80-180 ms in the cloud probe, more on old phones).
##
## This layer draws one tiny, almost transparent piece of every kind the game uses, with every
## shader it uses, in the very first frame: that frame is still covered by the boot splash, so the
## compiling happens there instead of during a run. Godot keeps compiled shaders in
## user://shader_cache, so later launches are quick. The layer sits under everything (layer -128),
## each piece is 2 px at 2% opacity, and it is freed after a few frames: nothing can be seen.
##
## Probe: tests/startup_probe.gd (run with MESA_SHADER_CACHE_DISABLE=true and an empty
## user://shader_cache to see a first launch).

const FRAMES := 3
const PX := 2.0

## Draw kinds: each is its own shader variant in the Compatibility renderer
##   rect   textures, sprites, ColorRect, glyphs      inst  particles (instanced)
##   poly   polygons, thick lines, circles, Line2D    prim  1 px lines, draw_primitive
var _jobs: Array = []
var _labels: Array = []
var _tex: Texture2D
var _left := FRAMES


## jobs: [material or null (the default canvas shader), "rect,poly,inst,prim"] pairs; only the
## variants a run really meets (found with tests/startup_probe.gd and MESA_SHADER_DUMP_PATH), as
## each extra one costs compile time at launch
## labels: Labels set up like the in-run words (size, outline, text): their letters are drawn once
## here, off screen, so the first PERFECT or score digit does not wait for its letters to be made
static func make(jobs: Array, tex: Texture2D, labels: Array = []) -> CanvasLayer:
	var w := new()
	w._jobs = jobs
	w._tex = tex
	w._labels = labels
	return w


func _ready() -> void:
	layer = -128
	var at := get_viewport().get_visible_rect().size / 2.0
	var i := 0
	for j in _jobs:
		var m: Material = j[0]
		for kind in String(j[1]).split(","):
			_add(m, kind, at + Vector2(i * 3.0, 0.0))
			i += 1
	for l in _labels:
		var c := l as Control
		c.position = Vector2(-4000.0, -4000.0)
		c.modulate = Color(1, 1, 1, 0.0)
		add_child(c)


func _process(_delta: float) -> void:
	_left -= 1
	if _left <= 0:
		queue_free()


func _add(m: Material, kind: String, at: Vector2) -> void:
	var c := Color(1, 1, 1, 0.02)
	var node: CanvasItem
	match kind:
		"rect":
			var s := Sprite2D.new()
			s.texture = _tex
			s.centered = false
			s.scale = Vector2.ONE * PX / maxf(1.0, float(_tex.get_width()))
			node = s
		"poly":
			var d := Node2D.new()
			d.draw.connect(func() -> void:
				d.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(PX, 0), Vector2(PX, PX), Vector2(0, PX)]), Color.WHITE))
			node = d
		"prim":
			var d := Node2D.new()
			d.draw.connect(func() -> void: d.draw_line(Vector2.ZERO, Vector2(PX, PX), Color.WHITE))
			node = d
		"inst":
			var p := CPUParticles2D.new()
			p.texture = _tex
			p.amount = 1
			p.lifetime = 0.5
			p.scale_amount_min = PX / maxf(1.0, float(_tex.get_width()))
			p.scale_amount_max = p.scale_amount_min
			p.gravity = Vector2.ZERO
			p.initial_velocity_min = 0.0
			p.initial_velocity_max = 0.0
			p.explosiveness = 1.0
			p.emitting = true
			node = p
		_:
			return
	node.position = at
	node.modulate = c
	node.material = m
	add_child(node)
