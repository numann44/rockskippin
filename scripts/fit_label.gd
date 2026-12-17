class_name FitLabel
extends Label
## A one-line label that shrinks its font a little when its (translated) text is wider than the room
## it was placed in, so a long word in another language stays inside its button, plate or card.
## The room is the width the label's anchors and offsets give it; a label laid out by a container,
## a wrapping label and a label wider than its text are left alone. English is never touched.

## The font size the code gave the label (taken again whenever the code changes it)
var base_size := 0
var _mine := -1
## The smallest share of base_size it may shrink to
var min_k := 0.6
var _seen_text := ""
var _seen_w := -1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW or what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSLATION_CHANGED:
		_fit()


func _room() -> float:
	var p := get_parent() as Control
	if p == null or p is Container:
		return -1.0
	return (anchor_right - anchor_left) * p.size.x + offset_right - offset_left


func _fit() -> void:
	if Loc.lang == "en" or autowrap_mode != TextServer.AUTOWRAP_OFF:
		return
	var cur := get_theme_font_size("font_size")
	if cur != _mine:
		base_size = cur
		_seen_text = ""
	if base_size <= 0:
		return
	var w := _room()
	var shown := atr(text)
	if shown == _seen_text and is_equal_approx(w, _seen_w):
		return
	_seen_text = shown
	_seen_w = w
	if w <= 0.0 or shown == "":
		return
	var font := get_theme_font("font")
	var outline := float(get_theme_constant("outline_size"))
	var fs := base_size
	var low := int(base_size * min_k)
	while fs > low and font.get_multiline_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + outline > w:
		fs -= 2
	_mine = fs
	if fs != cur:
		add_theme_font_size_override("font_size", fs)
