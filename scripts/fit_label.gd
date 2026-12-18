class_name FitLabel
extends Label
## A label that shrinks its font a little when its (translated) text needs more room than the English
## did, so a long word in another language stays inside its button, plate or card:
## - one line: no wider than the room its anchors and offsets give it (and than the English, when
##   `english` is set); letters no taller or deeper than English letters reach (_fit_height);
## - wrapping: no more lines than the English (or max_lines).
## English is never touched.

## The font size the code gave the label (taken again whenever the code changes it)
var base_size := 0
var _mine := -1
## The smallest share of base_size it may shrink to
var min_k := 0.6
## The English this label shows in English, when the place was tuned to it: a translation then
## takes no more room than the English does, even in a row (HBox) or a wrapping block (where it
## keeps the English number of lines)
var english := ""
## A wrapping label with max_lines: the height its lines must fit in (the size the code gave it;
## a label grows to fit its lines otherwise)
var fit_height := 0.0
## The widest it may be, whatever the room (0 = no such limit): for a word in a row (HBox) that has
## to leave room for the row's other things
var max_w := 0.0
## The height of the line the letters must stay inside (0 = the band English letters use): for
## lines packed close one under the other
var ink_room := 0.0
## How far below the baseline the letters may reach, per font size (a label sitting right on
## something drawn under it may allow less than English descenders, see INK_DOWN)
var ink_down := INK_DOWN
## A hand-placed label right above something drawn (ink_down set): how far it may go up so its
## letters clear the thing, instead of getting smaller (the layout check knows it as "lift")
var lift_room := 0.0
var _pos0 := INF
## Set by the code that already made the letters clear their neighbours (see main.unstack)
var no_height_fit := false
## How much wider than the English it may be, where the place has a little room to spare
var slack := 1.0
## A wrapping label: the most lines its translation may take (0 = no limit)
var max_lines := 0
## A wrapping label: room kept free at each side inside its box, outside English (fuller lines of
## a translation then stay as clear of a panel's rim as the shorter English lines do)
var pad_x := 0.0
## The largest font size it may use (0 = base_size): set by same_size() so labels read as one set
## (a row of icon names, the lines of one text) take the size of the one that had to shrink most
var cap_size := 0
## The labels of its set (itself included), see same_size()
var peers: Array = []
static var _syncing := false
var _seen_text := ""
var _seen_w := -1.0


func _init() -> void:
	# A label placed by hand keeps the width the code gave it: it does not grow to a longer
	# translation before _fit can make the font smaller (a label in a row is sized by its row)
	if Loc.lang != "en":
		text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED and get_parent() is Container:
		text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	# (also when it comes into view: a set is evened out before its first frame is drawn)
	if what == NOTIFICATION_DRAW or what == NOTIFICATION_RESIZED or what == NOTIFICATION_TRANSLATION_CHANGED \
			or (what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree()):
		_fit()
		if not peers.is_empty() and not _syncing:
			_syncing = true
			same_size(peers)
			_syncing = false


func _room() -> float:
	var p := get_parent() as Control
	if p == null or p is Container:
		return -1.0
	return (anchor_right - anchor_left) * p.size.x + offset_right - offset_left


func _fit() -> void:
	if Loc.lang == "en":
		return
	if autowrap_mode != TextServer.AUTOWRAP_OFF:
		_fit_lines()
		return
	var cur := get_theme_font_size("font_size")
	if cur != _mine:
		base_size = cur
		_seen_text = ""
	if base_size <= 0:
		return
	var w := _room()
	if english != "":
		var ew := get_theme_font("font").get_multiline_string_size(english, HORIZONTAL_ALIGNMENT_LEFT, -1, base_size).x + float(get_theme_constant("outline_size"))
		# The English may run past the room it was given (it was tuned by eye, not by the box): then
		# the English width is the room
		w = ew * slack if w <= 0.0 or w < ew else minf(w, ew * slack)
	if max_w > 0.0:
		w = max_w if w <= 0.0 else minf(w, max_w)
	var shown := atr(text)
	if shown == _seen_text and is_equal_approx(w, _seen_w):
		return
	_seen_text = shown
	_seen_w = w
	if shown == "":
		return
	var font := get_theme_font("font")
	var outline := float(get_theme_constant("outline_size"))
	var fs := base_size if cap_size <= 0 else mini(base_size, cap_size)
	var low := int(base_size * min_k)
	while w > 0.0 and fs > low and font.get_multiline_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + outline > w:
		fs -= 2
	if not no_height_fit:
		fs = _fit_height(shown, fs)
	if lift_room > 0.0:
		_lift(shown, fs)
	_mine = fs
	if fs != cur:
		add_theme_font_size_override("font_size", fs)


## A wrapping label: as many lines as the English (or max_lines) at most, shrinking a little
func _fit_lines() -> void:
	var cur := get_theme_font_size("font_size")
	if cur != _mine:
		base_size = cur
		_seen_text = ""
	if base_size <= 0 or size.x <= 0.0:
		return
	var shown := atr(text)
	if shown == _seen_text and is_equal_approx(size.x, _seen_w):
		return
	_seen_text = shown
	_seen_w = size.x
	if pad_x > 0.0 and not is_equal_approx(get_theme_stylebox("normal").content_margin_left, pad_x):
		var sb: StyleBox = get_theme_stylebox("normal").duplicate() if get_theme_stylebox("normal") else StyleBoxEmpty.new()
		sb.content_margin_left = pad_x
		sb.content_margin_right = pad_x
		add_theme_stylebox_override("normal", sb)
	var limit := max_lines
	var font := get_theme_font("font")
	if english != "":
		limit = _lines_of(english, font, base_size)
	if limit <= 0:
		return
	var fs := base_size if cap_size <= 0 else mini(base_size, cap_size)
	var low := int(base_size * min_k)
	var room_h := fit_height if fit_height > 0.0 else size.y
	while fs > low and (_lines_of(shown, font, fs) > limit or (max_lines > 0 and _lines_of(shown, font, fs) * font.get_height(fs) > room_h - 6.0) or _word_too_wide(shown, font, fs)):
		fs -= 2
	_mine = fs
	if fs != cur:
		add_theme_font_size_override("font_size", fs)
	if fit_height > 0.0 and not is_equal_approx(size.y, fit_height):
		set_deferred("size", Vector2(size.x, fit_height))


## Where English letters reach (accented capitals up, descenders and ¡ down), per font size: a
## script whose marks reach further (Indic vowel signs, Arabic dots, stacked Vietnamese accents) gets
## a little smaller, so it touches nothing that the English line clears
const INK_UP := 0.98
const INK_DOWN := 0.24


func _fit_height(shown: String, fs: int) -> int:
	if shown.contains("\n") or base_size <= 0:
		return fs
	var font := get_theme_font("font")
	# The band English letters may use at the code's size, measured from the label's middle (a
	# smaller font sits closer to the middle, so getting smaller brings the letters back in)
	var b := base_size
	var mid_b := font.get_ascent(b) - font.get_height(b) / 2.0
	var top_lim := mid_b - INK_UP * b
	var low_lim := mid_b + (INK_DOWN if lift_room > 0.0 else ink_down) * b
	if ink_room > 0.0:
		var o := float(get_theme_constant("outline_size")) / 2.0
		top_lim = -ink_room / 2.0 + o
		low_lim = ink_room / 2.0 - o
	# Lines packed close (ink_room) may go a little smaller still: Telugu or Bengali words reach
	# about one and a half times as high as English capitals
	var low := int(b * (0.7 if ink_room > 0.0 or (ink_down < INK_DOWN and lift_room <= 0.0) else 0.8))
	while fs > low:
		var span := Loc.ink_span(shown, fs)
		var mid := font.get_ascent(fs) - font.get_height(fs) / 2.0
		if mid + span.x >= top_lim and mid + span.y <= low_lim:
			break
		fs -= 2
	return fs


func _lift(shown: String, fs: int) -> void:
	var font := get_theme_font("font")
	if _pos0 == INF:
		_pos0 = position.y
	var b := base_size
	var low_lim := font.get_ascent(b) - font.get_height(b) / 2.0 + ink_down * b
	var low := font.get_ascent(fs) - font.get_height(fs) / 2.0 + Loc.ink_span(shown, fs).y
	var up := clampf(ceilf(low - low_lim), 0.0, lift_room)
	position.y = _pos0 - up
	set_meta("lift", int(up))


## A word wider than the label would be cut in two across lines: the label gets smaller instead
## (languages written without spaces break between letters anyway)
func _word_too_wide(s: String, font: Font, fs: int) -> bool:
	if Loc.lang in Loc.NO_SPACES:
		return false
	var room := size.x - 2.0 * pad_x - float(get_theme_constant("outline_size"))
	for w in s.replace("\n", " ").split(" ", false):
		if font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			return true
	return false


func _lines_of(s: String, font: Font, fs: int) -> int:
	var p := TextParagraph.new()
	p.width = size.x - 2.0 * pad_x
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	p.add_string(s, font, fs)
	return p.get_line_count()


## Labels that read as one set all take the size of the one that had to shrink most (outside English)
static func same_size(labels: Array) -> void:
	if Loc.lang == "en":
		return
	var low := 1 << 20
	for l in labels:
		if is_instance_valid(l):
			low = mini(low, (l as Label).get_theme_font_size("font_size"))
	for l in labels:
		if is_instance_valid(l) and l is FitLabel and (l as FitLabel).cap_size != low:
			(l as FitLabel).cap_size = low
			(l as FitLabel)._seen_text = ""
			(l as FitLabel)._fit()
