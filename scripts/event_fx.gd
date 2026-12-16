extends Control
## Screen-space looks that tell a wind gust and a RUSH apart (presentation only, PREVIEW).
## look 1 "Breeze & Glow":   wind = thin curved wisps + map bits; RUSH = warm glow at the screen sides
##                           that beats on each RUSH landing (+ warm ribbon trail, scripts/rush_trail.gd)
## look 2 "Bits & Echo":     wind = map bits only, tumbling the way the wind blows; RUSH = stone echoes
##                           (rush_trail.gd) and a slightly tighter camera, no screen overlay
## look 3 "Surface & Beat":  wind = ripple dashes running along the liquid surface + low wisps;
##                           RUSH = warm aura behind the stone (rush_trail.gd) + a short warm frame
##                           flash on each RUSH landing
## look 4 = the user's pick (2026-12-14): wind from look 1, RUSH from look 2
## looks 5..7 = wind from look 1 with calmer RUSH options (user rejected the stone echoes):
##   5 = slight camera zoom + one short soft warm trail, 6 = warm rim on the stone itself + zoom,
##   7 = gentle dark-warm vignette at the screen edges (beats on each RUSH landing) + zoom
## look 8 = FINAL pick (user 2026-12-14): wind from look 1, RUSH = warm stone (6) + dark warm edges (7)
## Art (pack 36, optional, code shapes until it arrives): fx_wind_wisp_1..3 (white, tinted here) and
## fx_wind_bit_<map>_1..2 (two small native bits per map)
## All shapes are code-drawn placeholders until the user's art arrives.

const Art := preload("res://scripts/art.gd")
const RUSH_COLOR := Color("#ff9f1c")

var look := 1
## 0..1 how much of the gust / RUSH is showing (eased by main.gd)
var gust_k := 0.0
var rush_k := 0.0
## 1 = tailwind (blows right), -1 = headwind (blows left)
var gust_dir := 1
## Screen y of the liquid surface under the stone, and the stone's screen position
var surface_y := 1200.0
var stone_pos := Vector2(400, 1100)
## Map id, for the bits' shape and colors
var map_id := "lake_morning"
## RUSH landings so far (a change makes the beat)
var rush_hops := 0
## Wisp tint (the gust's own color, mixed toward white)
var wind_tint := Color.WHITE

var _t := 0.0
var _beat := 0.0
var _last_hops := -1
var _wisps: Array[Vector4] = []   # x (0..1.4), y (0..1 in band), length, phase
var _bits: Array[Vector4] = []    # x, y, spin, size
var _ripples: Array[Vector3] = [] # x, offset below surface, length
var _edge: GradientTexture2D
var _wisp_tex: Array[Texture2D] = []
var _bit_tex: Array[Texture2D] = []
var _bit_map := ""
## The RUSH edge darkening / side glow: one shader rect, so the fade is smooth on any screen height
## (it was drawn as 12 stacked strips, which showed as bands on tall phones)
var _edges: ColorRect
var _edges_mat: ShaderMaterial

const EDGE_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 0.0;
uniform vec2 rect_size = vec2(1080.0, 1920.0);
// Width of the darkening at each side, and where (from the top) it starts fading in
uniform float side_w = 170.0;
uniform float top_y = 420.0;
// Share of the height below top_y over which the sides fade in (smoothstep)
uniform float fade_k = 0.5;
// Height of the darkening along the bottom edge (0 = none)
uniform float bottom_w = 0.0;

void fragment() {
	vec2 p = UV * rect_size;
	float dx = min(p.x, rect_size.x - p.x);
	float side = clamp(1.0 - dx / side_w, 0.0, 1.0);
	float u = (p.y - top_y) / max(rect_size.y - top_y, 1.0);
	float a = side * smoothstep(0.0, fade_k, u);
	if (bottom_w > 0.0) {
		a = max(a, clamp(1.0 - (rect_size.y - p.y) / bottom_w, 0.0, 1.0));
	}
	COLOR = vec4(tint.rgb, tint.a * amount * a);
}
"""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 5:
		_wisps.append(Vector4(rng.randf() * 1.4, rng.randf(), rng.randf_range(0.14, 0.24), rng.randf() * TAU))
	for i in 16:
		_bits.append(Vector4(rng.randf() * 1.4, rng.randf(), rng.randf_range(-1.0, 1.0), rng.randf_range(0.7, 1.3)))
	for i in 10:
		_ripples.append(Vector3(rng.randf() * 1.4, rng.randf_range(14.0, 160.0), rng.randf_range(70.0, 140.0)))
	for i in 3:
		var t: Texture2D = Art.tex("fx_wind_wisp_%d" % (i + 1))
		if t:
			_wisp_tex.append(t)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_edge = GradientTexture2D.new()
	_edge.gradient = g
	_edge.width = 128
	_edge.height = 4
	_edge.fill_from = Vector2(0, 0)
	_edge.fill_to = Vector2(1, 0)
	var sh := Shader.new()
	sh.code = EDGE_SHADER
	_edges_mat = ShaderMaterial.new()
	_edges_mat.shader = sh
	_edges = ColorRect.new()
	_edges.material = _edges_mat
	_edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edges.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edges.visible = false
	add_child(_edges)


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.001)
	if rush_hops != _last_hops:
		if _last_hops >= 0 and rush_hops > _last_hops and rush_k > 0.3:
			_beat = 1.0
		_last_hops = rush_hops
	_beat = maxf(0.0, _beat - dt * 2.6)
	if gust_k <= 0.01 and rush_k <= 0.01 and _beat <= 0.0:
		if visible:
			visible = false
		return
	visible = true
	_t += dt
	var d := float(gust_dir)
	var drift := dt * d
	for i in _wisps.size():
		var w := _wisps[i]
		w.x = fposmod(w.x + drift * (0.32 + w.z * 0.6), 1.4)
		_wisps[i] = w
	for i in _bits.size():
		var b := _bits[i]
		b.x = fposmod(b.x + drift * (0.38 + 0.12 * b.w), 1.4)
		_bits[i] = b
	for i in _ripples.size():
		var r := _ripples[i]
		r.x = fposmod(r.x + drift * 0.22, 1.4)
		_ripples[i] = r
	queue_redraw()


func _draw() -> void:
	_edges.visible = false
	if gust_k > 0.01:
		match look:
			1, 4, 5, 6, 7, 8:
				_draw_wisps(Rect2(0, surface_y - 430.0, size.x, 360.0), 1.0)
				_draw_bits(7, Rect2(0, surface_y - 400.0, size.x, 330.0))
			2:
				_draw_bits(16, Rect2(0, surface_y - 480.0, size.x, 430.0))
			3:
				_draw_ripples()
				_draw_wisps(Rect2(0, surface_y - 150.0, size.x, 110.0), 0.9)
	if rush_k > 0.01 or _beat > 0.0:
		match look:
			1:
				_draw_side_glow(0.10 + 0.08 * rush_k + 0.26 * _beat, 0.13 + 0.05 * _beat)
			3:
				_draw_frame_flash(0.45 * _beat)
			7, 8:
				_draw_vignette(0.30 * rush_k + 0.12 * _beat)


## Thin curved wisps with fading ends, drifting the way the wind blows
func _draw_wisps(band: Rect2, alpha_mul: float) -> void:
	var c := Color.WHITE.lerp(wind_tint, 0.25)
	if not _wisp_tex.is_empty():
		for i in _wisps.size():
			var w := _wisps[i]
			var t: Texture2D = _wisp_tex[i % _wisp_tex.size()]
			var len_px := w.z * size.x
			var hh := len_px * float(t.get_height()) / float(t.get_width())
			var pos := Vector2((w.x - 0.2) * size.x, band.position.y + w.y * band.size.y + sin(w.w + _t * 2.2) * 8.0)
			var a := clampf(sin(clampf(w.x / 1.4, 0.0, 1.0) * PI) * 2.0, 0.0, 1.0) * 0.8 * gust_k * alpha_mul
			# The art blows right; a headwind mirrors it
			if gust_dir < 0:
				draw_set_transform(Vector2(2.0 * pos.x + len_px, 0.0), 0.0, Vector2(-1, 1))
			draw_texture_rect(t, Rect2(pos, Vector2(len_px, hh)), false, Color(c, a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	for w in _wisps:
		var n := 14
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var len_px := w.z * size.x
		var x0 := (w.x - 0.2) * size.x
		var y0 := band.position.y + w.y * band.size.y
		for k in n:
			var u := float(k) / float(n - 1)
			var x := x0 + u * len_px
			var y := y0 + sin(u * 5.0 + w.w + _t * 2.2) * 9.0 + u * u * 14.0 * float(-gust_dir) * 0.0
			pts.append(Vector2(x, y))
			# Fade at both ends, brighter toward the leading end
			var lead := u if gust_dir > 0 else 1.0 - u
			cols.append(Color(c, sin(u * PI) * (0.5 + 0.4 * lead) * gust_k * alpha_mul))
		draw_polyline_colors(pts, cols, 7.0, true)


## Small map bits (leaves, sand, snow...) tumbling in the wind
func _draw_bits(count: int, band: Rect2) -> void:
	if _bit_map != map_id:
		_bit_map = map_id
		_bit_tex.clear()
		for k in 2:
			var t: Texture2D = Art.tex("fx_wind_bit_%s_%d" % [map_id, k + 1])
			if t:
				_bit_tex.append(t)
	var cols := _bit_colors()
	for i in mini(count, _bits.size()):
		var b := _bits[i]
		var p := Vector2((b.x - 0.2) * size.x, band.position.y + b.y * band.size.y + sin(_t * 3.0 + b.z * 5.0) * 14.0)
		var a := gust_k * clampf(sin(clampf(b.x / 1.4, 0.0, 1.0) * PI) * 2.0, 0.0, 1.0)
		var c: Color = cols[i % cols.size()]
		c.a *= a
		var s := 22.0 * b.w
		var rot := _t * 4.0 * b.z * float(gust_dir)
		draw_set_transform(p, rot, Vector2.ONE)
		if not _bit_tex.is_empty():
			var bt: Texture2D = _bit_tex[i % _bit_tex.size()]
			var bs := 2.0 * s
			draw_texture_rect(bt, Rect2(-Vector2(bs, bs) * 0.5, Vector2(bs, bs)), false, Color(1, 1, 1, c.a))
			continue
		match map_id:
			"frozen_lake", "space":
				draw_circle(Vector2.ZERO, s * 0.42, c)
			"tropical_beach":
				draw_circle(Vector2.ZERO, s * 0.3, c)
			"candy_land":
				draw_line(Vector2(-s * 0.55, 0), Vector2(s * 0.55, 0), c, s * 0.42, true)
			"lava_volcano", "chocolate_factory":
				draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.6, -s * 0.2), Vector2(s * 0.5, -s * 0.35), Vector2(s * 0.4, s * 0.3), Vector2(-s * 0.3, s * 0.35)]), c)
			_:
				# A leaf: pointed ellipse with a darker midrib
				var leaf := PackedVector2Array()
				for k in 12:
					var u := float(k) / 12.0 * TAU
					leaf.append(Vector2(cos(u) * s, sin(u) * s * 0.42 * (1.0 - 0.5 * absf(cos(u)))))
				draw_colored_polygon(leaf, c)
				draw_line(Vector2(-s, 0), Vector2(s, 0), Color(c.darkened(0.35), c.a), 1.6, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _bit_colors() -> Array:
	match map_id:
		"tropical_beach":
			return [Color("#f2d79b"), Color("#e8c27a"), Color("#fff1cf")]
		"swamp":
			return [Color("#9aa84a"), Color("#c9b878"), Color("#6f8a3a")]
		"frozen_lake":
			return [Color(1, 1, 1, 0.95), Color("#dff3ff")]
		"candy_land":
			return [Color("#ff8fc8"), Color("#8fe3d0"), Color("#ffe27a"), Color("#b9a4ff")]
		"chocolate_factory":
			return [Color("#7b4a2b"), Color("#a8714a"), Color("#d9b48a")]
		"lava_volcano":
			return [Color("#5e5552"), Color("#7d716c"), Color("#ff8a3d")]
		"space":
			return [Color("#e8e4ff"), Color("#c7d6ff")]
	return [Color("#7cb342"), Color("#a5c955"), Color("#d8a64a")]


## Short dashes running along the liquid surface: the wind ruffling it
func _draw_ripples() -> void:
	var c := Color(1, 1, 1, 0.8 * gust_k)
	for r in _ripples:
		var x := (r.x - 0.2) * size.x
		var y := surface_y + r.y
		var l := r.z
		var pts := PackedVector2Array()
		for k in 7:
			var u := float(k) / 6.0
			pts.append(Vector2(x + u * l, y - sin(u * PI) * 5.0))
		draw_polyline(pts, Color(c, c.a * clampf(sin(clampf(r.x / 1.4, 0.0, 1.0) * PI) * 2.0, 0.0, 1.0)), 5.0, true)


## Warm glow along both screen sides (top part kept clear for the HUD), strongest low down by
## the liquid and fading out toward the HUD at the top
func _draw_side_glow(alpha: float, width_k: float) -> void:
	var a0 := clampf(alpha, 0.0, 0.6) * maxf(rush_k, _beat)
	_show_edges(Color(RUSH_COLOR, 1.0), a0, size.x * width_k, size.y * 0.18, 0.55, 0.0)


## Shows the shader rect with these settings (see EDGE_SHADER)
func _show_edges(tint: Color, amount: float, side_w: float, top_y: float, fade_k: float, bottom_w: float) -> void:
	if amount <= 0.0:
		return
	_edges_mat.set_shader_parameter("tint", tint)
	_edges_mat.set_shader_parameter("amount", amount)
	_edges_mat.set_shader_parameter("rect_size", size)
	_edges_mat.set_shader_parameter("side_w", maxf(side_w, 1.0))
	_edges_mat.set_shader_parameter("top_y", top_y)
	_edges_mat.set_shader_parameter("fade_k", fade_k)
	_edges_mat.set_shader_parameter("bottom_w", bottom_w)
	_edges.visible = true


## A short warm flash around the whole frame on a RUSH landing
func _draw_frame_flash(alpha: float) -> void:
	if alpha <= 0.0:
		return
	var c := Color(RUSH_COLOR, alpha)
	var w := size.x * 0.07
	draw_texture_rect(_edge, Rect2(0, 0, w, size.y), false, c)
	draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	draw_texture_rect(_edge, Rect2(0, 0, w, size.y), false, c)
	draw_set_transform(Vector2(0, size.y), -PI / 2.0, Vector2.ONE)
	draw_texture_rect(_edge, Rect2(0, 0, w, size.x), false, c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Soft darkening around the screen edges (warm brown, reads on bright and on orange maps alike)
func _draw_vignette(alpha: float) -> void:
	var w := size.x * 0.16
	_show_edges(Color("#3a1d0e"), alpha, w, size.y * 0.22, 0.5, w * 0.8)
