extends Node2D
## Distance buoys every 25 m, bobbing on the stone's water line. They are smaller and faded toward
## the water color with a quiet label, so they mark distance without pulling the eye. One special
## buoy marks the player's record distance (optional art: buoy_record, else the bullseye buoy).

var tex: Texture2D
var record_tex: Texture2D
var start_x := 0.0
var px_per_meter := 50.0
var every_m := 25
var view_center_x := 0.0
## World y of the buoys (the stone skims the liquid at y = 0)
var lane_y := 0.0
## Water color the regular buoys fade toward
var water_color := Color("#4f9ea6")
## Record distance in meters (0 = no record yet)
var record_m := 0
var font: Font
## World x of obstacles: no buoy is drawn this close to one, so they never overlap
var avoid: Array = []
const AVOID_DIST := 170.0
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var f := font if font else ThemeDB.fallback_font
	var spacing := every_m * px_per_meter
	var first := maxi(1, int(floor((view_center_x - 700.0 - start_x) / spacing)))
	var faded := Color.WHITE.lerp(water_color, 0.4)
	faded.a = 0.6
	for i in range(first, first + 3):
		var m := i * every_m
		# The record buoy takes this spot instead when they would overlap
		if record_m > 0 and absi(m - record_m) * px_per_meter < 120.0:
			continue
		var x := start_x + i * spacing
		if _blocked(x):
			continue
		var bob := sin(_time * 2.0 + i) * 3.0
		var s := 56.0
		if tex:
			draw_texture_rect(tex, Rect2(x - s / 2.0, lane_y - s * 0.78 + bob, s, s), false, faded)
		else:
			draw_circle(Vector2(x, lane_y + bob - 8.0), 10.0, Color("#ff6b6b", 0.7))
		draw_string(f, Vector2(x - 40, lane_y - 52.0 + bob), "%d m" % m, HORIZONTAL_ALIGNMENT_CENTER, 80, 17, Color(1, 1, 1, 0.5))
	if record_m > 0:
		var rx := start_x + record_m * px_per_meter
		if absf(rx - view_center_x) < 900.0 and not _blocked(rx):
			var bob := sin(_time * 2.4) * 3.0
			var s := 62.0
			var t := record_tex if record_tex else tex
			if t:
				draw_texture_rect(t, Rect2(rx - s / 2.0, lane_y - s * 0.8 + bob, s, s), false)
			else:
				draw_circle(Vector2(rx, lane_y + bob - 10.0), 14.0, Color("#ffd166"))
			draw_string(f, Vector2(rx - 50, lane_y - 58.0 + bob), "BEST", HORIZONTAL_ALIGNMENT_CENTER, 100, 20, Color("#ffd166"))


func _blocked(x: float) -> bool:
	for a in avoid:
		if absf(x - float(a)) < AVOID_DIST:
			return true
	return false
