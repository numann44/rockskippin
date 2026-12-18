extends Control
## The missions screen: the player's rank on top (title + number, 3 dots for the missions inside this
## rank), then today's 3 missions as cards, the all-3 bonus and the time until new missions.
## A mission card: an icon (the throwable or the map it asks for; a flag for a general one), the
## mission text, a progress bar with "have/target", its gold, and a SWAP button (FREE for the day's
## first swap, then the coin price). A finished card shows DONE instead.
##
## It opens by itself on the first menu visit of each day (main.gd) and from the menu button.
##
## Art (all optional, plain placeholders until it arrives):
##   missions_card (960x290 card), missions_rank_<title> (8 badges: pebble, ripple, skipper, splasher,
##   wave_rider, tide_master, storm_skipper, legend), missions_icon_general,
##   missions_button_swap (wide pill), missions_check (done mark), ui_button_missions (menu),
##   pack 28: missions_button_collect, missions_bar_back / _fill_gold / _fill_green (nine-patch,
##   40 px ends), missions_icon_frame, missions_icon_plate, missions_card_done;
##   pack 31 (DAILY restyle): new card + bar art under the same names, missions_card_hard (HARD)

signal closed

const Num := preload("res://scripts/num.gd")
const Missions := preload("res://scripts/missions.gd")
const Art := preload("res://scripts/art.gd")
const Themes := preload("res://scripts/themes.gd")

const INK := Color("#2b2235")
const PANEL_TEXT := Color("#5a3d2b")
const CREAM := Color("#f7e4c3")
const GOLD := Color("#ffd166")
const GOLD_TEXT := Color("#d99a1e")
const TEAL := Color("#5bb8b0")
const GREEN := Color("#57cc99")
const CARD_W := 960.0
const CARD_H := 290.0
const CARD_Y0 := 470.0
const CARD_GAP := 34.0
## The most extra room each gap of the page takes on tall phones: under the rank block, between
## the cards, before the clock line (the rest of the spare height centres the page)
const GAP_HEAD := 150.0
const GAP_CARDS := 80.0
const GAP_TAIL := 110.0
## Rank badge size on screen (the art's disc is about 60% of its canvas; the rest is decoration)
const BADGE := 230.0

## main.gd, for its helpers, the gold and the missions data
var main: Node
var _box: Control
var _rank: Label
var _rank_badge: Control
var _rank_dots: Array = []
var _rank_hint: Label
var _cards: Array = []
var _swaps: Array = []
## COLLECT buttons: one per card (null when there is nothing to collect) and the all-3 bonus's
var _collects: Array = []
var _bonus_collect: Control
var _bonus: Label
## The DIAMOND mission's card (below the daily 3, only while there is one) and its COLLECT
var _long_card: Control
var _long_collect: Control
var _refresh_l: Label
var _back: Control
## A touch went down while this screen was up (see _input)
var _armed := false
var _clock := 0.0
## How far the lines under the cards moved down on this phone (_fit_top)
var _tail_dy := 0.0
var _end_gap := 0.0


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.12, 0.09, 0.18, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._anchor(_box, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-540, -850, 540, 850))
	add_child(_box)
	var title: Label = main._label(84, Color.WHITE)
	title.text = "DAILY"
	main._anchor(title, Vector4(0, 0, 1, 0), Vector4(0, 50, 0, 160))
	_box.add_child(title)

	# Rank: badge, "SKIPPER 9", the 3 dots of this rank, and what the next rank needs
	_rank_badge = _badge_placeholder()
	_rank_badge.position = Vector2(110, 160)
	_rank_badge.size = Vector2(BADGE, BADGE)
	_box.add_child(_rank_badge)
	_rank = main._label(72, Color.WHITE)
	_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rank.position = Vector2(355, 190)
	_rank.size = Vector2(600, 90)
	_box.add_child(_rank)
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 14)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.position = Vector2(359, 285)
	dots.size = Vector2(300, 46)
	_box.add_child(dots)
	for i in Missions.MISSIONS_PER_RANK:
		var d := _dot()
		dots.add_child(d)
		_rank_dots.append(d)
	_rank_hint = main._label(34, Color(1, 1, 1, 0.85))
	_rank_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_rank_hint.position = Vector2(359, 340)
	_rank_hint.size = Vector2(620, 50)
	_box.add_child(_rank_hint)

	for i in Missions.SLOTS.size():
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2((1080.0 - CARD_W) / 2.0, CARD_Y0 + i * (CARD_H + CARD_GAP))
		holder.size = Vector2(CARD_W, CARD_H)
		holder.pivot_offset = holder.size / 2.0
		_box.add_child(holder)
		_cards.append(holder)
		_swaps.append(null)
		_collects.append(null)

	_long_card = Control.new()
	_long_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_long_card.position = Vector2((1080.0 - CARD_W) / 2.0, CARD_Y0 + Missions.SLOTS.size() * (CARD_H + CARD_GAP))
	_long_card.size = Vector2(CARD_W, CARD_H)
	_box.add_child(_long_card)

	_bonus = main._label(44, Color.WHITE)
	main._anchor(_bonus, Vector4(0, 0, 1, 0), Vector4(0, 1450, 0, 1520))
	_box.add_child(_bonus)
	# The all-3 bonus's COLLECT sits right of its line once all 3 are done
	_bonus_collect = _pill_button("COLLECT", Vector2(180, 110), "missions_button_collect")
	_bonus_collect.position = Vector2(838, 1430)
	_box.add_child(_bonus_collect)
	_refresh_l = main._label(34, Color(1, 1, 1, 0.75))
	main._anchor(_refresh_l, Vector4(0, 0, 1, 0), Vector4(0, 1525, 0, 1580))
	_box.add_child(_refresh_l)

	var has_back := Art.tex("ui_button_back") != null
	_back = main._button("ui_button_back" if has_back else "ui_button_next", "<", 120)
	if _back is TextureRect and not has_back:
		(_back as TextureRect).flip_h = true
	var pad: float = main.top_pad()
	main._anchor(_back, Vector4(0, 0, 0, 0), Vector4(30, 40 + pad, 150, 160 + pad))
	add_child(_back)


func open() -> void:
	refresh()
	_armed = false


## The DAILY page in the room under the counter row (main.fit_box): on short phones it moves down
## and, with the DIAMOND card, is drawn a little smaller; on taller phones the spare height opens
## the gaps (under the rank, between the cards, before the clock) and the rest centres the page,
## so there is no empty half under the cards (user, 2026-12-16)
func _fit_top() -> void:
	var has_long: bool = not main.missions.long.is_empty()
	# The clock line ends 1580 in, or under the DIAMOND card (1827) while there is one
	var gaps := [GAP_HEAD, GAP_CARDS, GAP_CARDS]
	if has_long:
		gaps.append(GAP_CARDS)
	gaps.append(GAP_TAIL)
	var got: Array = main.fit_box(_box, 50.0, 1830.0 if has_long else 1580.0, gaps)
	var dy := float(got[0])
	for i in _cards.size():
		if i > 0:
			dy += float(got[i])
		(_cards[i] as Control).position.y = CARD_Y0 + i * (CARD_H + CARD_GAP) + dy
	if has_long:
		dy += float(got[3])
	_long_card.position.y = CARD_Y0 + Missions.SLOTS.size() * (CARD_H + CARD_GAP) + dy
	_end_gap = float(got[got.size() - 1])
	_tail_dy = dy + _end_gap
	_bonus.offset_top = 1450.0 + _tail_dy
	_bonus.offset_bottom = 1520.0 + _tail_dy
	_bonus_collect.position.y = 1430.0 + _tail_dy


func refresh() -> void:
	var ms = main.missions
	# The badge holds the number, the title stands next to it
	_rank.text = Missions.title_for(ms.rank())
	_shrink_to_fit(_rank, 600.0)
	for i in _rank_dots.size():
		_rank_dots[i].set_meta("on", i < ms.rank_step())
		_rank_dots[i].queue_redraw()
	var left: int = Missions.MISSIONS_PER_RANK - ms.rank_step()
	_rank_hint.text = Loc.f("{n} more to RANK {r}", {"n": left, "r": ms.rank() + 1})
	var num: Label = _rank_badge.get_meta("num")
	num.text = str(ms.rank())
	# Three digits get smaller so the number stays inside the disc
	num.add_theme_font_size_override("font_size", 60 if ms.rank() < 100 else 46)
	var title_id := Missions.title_for(ms.rank()).to_lower().replace(" ", "_")
	(_rank_badge.get_meta("pic") as TextureRect).texture = Art.tex("missions_rank_" + title_id)
	_rank_badge.queue_redraw()
	for i in _cards.size():
		_fill_card(i)
	_fill_long()
	_fit_top()
	# The clock line goes under the DIAMOND card while there is one
	var clock_y := 1525.0 + _tail_dy if ms.long.is_empty() else _long_card.position.y + CARD_H + 40.0 + _end_gap
	_refresh_l.offset_top = clock_y
	_refresh_l.offset_bottom = clock_y + 55.0
	_bonus.visible = Missions.ALL_DONE_BONUS > 0
	_bonus.text = Loc.t("ALL 3 DONE") + "  " + Num.plus(Missions.ALL_DONE_BONUS)
	_bonus.add_theme_color_override("font_color", GOLD if ms.all_done() else Color.WHITE)
	_bonus_collect.visible = ms.can_collect_bonus()
	# With its button showing, the line moves left so the two sit side by side
	_bonus.offset_right = -260.0 if _bonus_collect.visible else 0.0
	_update_clock()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock -= delta
	if _clock <= 0.0:
		_update_clock()


## "NEW GOALS IN 9h 41m": time left until local midnight
func _update_clock() -> void:
	_clock = 20.0
	var left := int(ceil(main._seconds_to_next_day()))
	_refresh_l.text = Loc.f("NEW GOALS IN {time}", {"time": Loc.f("{h}h {m}m", {"h": left / 3600, "m": "%02d" % ((left % 3600) / 60)})})


func _fill_card(i: int) -> void:
	var holder: Control = _cards[i]
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	var ms = main.missions
	if i >= ms.list.size():
		return
	var m: Dictionary = ms.list[i]
	var done := bool(m["done"])
	# A HARD mission (double gold) has its own coral card; finished ones turn green as before
	var card_tex := Art.tex("missions_card_hard") if bool(m.get("hard", false)) else null
	if card_tex == null:
		card_tex = Art.tex("missions_card")
	var done_tex := Art.tex("missions_card_done") if done else null
	if done_tex:
		holder.add_child(_card_rect(done_tex, holder.size))
	elif card_tex:
		holder.add_child(_card_rect(card_tex, holder.size))
	else:
		holder.add_child(_panel(Rect2(Vector2.ZERO, holder.size), Color(CREAM, 0.96), INK, 7, 44))
	if done and not done_tex:
		holder.add_child(_panel(Rect2(Vector2.ZERO, holder.size), Color(GREEN, 0.22), Color(0, 0, 0, 0), 0, 44))

	# Icon: the throwable, the map, or the general flag
	var icon_r := Rect2(34, 50, 190, 190)
	holder.add_child(_icon(m, icon_r))

	# No caption words on the cards (user: "DAILY", "HARD STONE", "WORLD" read badly): the icon
	# says what the mission is about, a HARD one has its coral card and double gold
	var txt: Label = main._label(46, PANEL_TEXT, false)
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.set("max_lines", 2)
	txt.text = Missions.text(m)
	# Centred in the space above the bar (no caption line any more)
	txt.position = Vector2(250, 34)
	txt.size = Vector2(500, 160)
	holder.add_child(txt)
	_shrink_lines(txt, 500.0, 2)

	# Progress bar and "have/target"
	var frac := clampf(float(m["have"]) / maxf(1.0, float(m["target"])), 0.0, 1.0)
	if done:
		frac = 1.0
	var bar := Rect2(250, 208, 320, 40)
	var back_tex := Art.tex("missions_bar_back")
	var fill_tex := Art.tex("missions_bar_fill_green" if done else "missions_bar_fill_gold")
	if back_tex and fill_tex:
		holder.add_child(_bar_piece(back_tex, bar.position, bar.size.x))
		if frac > 0.0:
			# The fill art sits 6 px (at shown size) inside the groove on every side
			holder.add_child(_bar_piece(fill_tex, bar.position, maxf(52.0, bar.size.x * frac), GREEN if done else GOLD))
	else:
		holder.add_child(_panel(bar, Color(INK, 0.18), INK, 4, 20))
		if frac > 0.0:
			holder.add_child(_panel(Rect2(bar.position, Vector2(maxf(40.0, bar.size.x * frac), bar.size.y)), GREEN if done else GOLD, INK, 4, 20))
	var prog: Label = main._label(34, PANEL_TEXT, false)
	prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	prog.text = Missions.progress_text(m)
	prog.position = Vector2(584, 204)
	prog.size = Vector2(176, 48)
	holder.add_child(prog)
	_shrink_to_fit(prog, 176.0)
	# A finished card's full bar says it all: no numbers next to COLLECT or the tick
	prog.visible = not done

	# Gold: coin and +30, top right
	var coin: Control = main._coin_icon(64)
	coin.position = Vector2(764, 34)
	coin.size = Vector2(64, 64)
	holder.add_child(coin)
	var g: Label = main._label(48, GOLD_TEXT, false)
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	g.text = Num.plus(Missions.gold_of(m))
	g.position = Vector2(834, 28)
	g.size = Vector2(92, 76)
	holder.add_child(g)
	_shrink_to_fit(g, 92.0)

	if done and ms.can_collect(i):
		# Finished, gold not taken yet: COLLECT where SWAP was
		_swaps[i] = null
		var cb := _pill_button("COLLECT", Vector2(170, 104), "missions_button_collect")
		cb.position = Vector2(752, 146)
		holder.add_child(cb)
		_collects[i] = cb
		return
	_collects[i] = null
	if done:
		_swaps[i] = null
		var check := Art.tex("missions_check")
		if check:
			holder.add_child(_tex_rect(check, Rect2(808, 134, 114, 114)))
		else:
			var d: Label = main._label(50, GREEN, true)
			d.text = "DONE"
			d.position = Vector2(770, 160)
			d.size = Vector2(170, 80)
			d.rotation = -0.08
			holder.add_child(d)
		return
	# SWAP: FREE for the first one of the day, then the coin price
	var price: int = ms.swap_price()
	var sw := Control.new()
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (as wide as COLLECT, which takes its place once the mission is done)
	sw.position = Vector2(752, 146)
	sw.size = Vector2(170, 104)
	sw.pivot_offset = sw.size / 2.0
	holder.add_child(sw)
	var sw_tex := Art.tex("missions_button_swap")
	if Art.has("kit_button_secondary"):
		sw.add_child(main.kit_button("secondary", "", sw.size.x, sw.size.y))
	elif sw_tex:
		sw.add_child(_tex_rect(sw_tex, Rect2(Vector2.ZERO, sw.size)))
	else:
		var p := _panel(Rect2(Vector2.ZERO, sw.size), TEAL, INK, 6, 30)
		(p.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 12
		sw.add_child(p)
	# Only FREE, or the coin and its price: the button itself says it swaps (the SWAP word above
	# them made both too small in longer languages)
	var pl: Label = main._label(44, GOLD if price > 0 else Color.WHITE)
	pl.text = "FREE" if price == 0 else Num.fmt(price)
	pl.position = Vector2(0, 0)
	pl.size = Vector2(sw.size.x, sw.size.y - sw.size.y * 0.06)
	if price == 0:
		# (a long FREE keeps a margin to the button's ends)
		pl.set("max_w", sw.size.x - 2.0 * 14.0)
	else:
		var cs := 44.0
		var tw: float = pl.get_theme_font("font").get_string_size(pl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x \
				+ float(pl.get_theme_constant("outline_size"))
		var x0 := roundf((sw.size.x - (cs + 6.0 + tw)) / 2.0)
		var c2: Control = main._coin_icon(int(cs))
		c2.position = Vector2(x0, roundf((pl.size.y - cs) / 2.0))
		c2.size = Vector2(cs, cs)
		sw.add_child(c2)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		pl.position.x = x0 + cs + 6.0
		pl.size.x = sw.size.x - pl.position.x
	sw.add_child(pl)
	_swaps[i] = sw


## The DIAMOND mission: a bigger one-day mission (about 8 runs, any throwable or map) that comes
## every 3-4 days and pays diamonds. Same card, bar and COLLECT art as the daily ones, the diamond
## in the icon frame; no SWAP.
func _fill_long() -> void:
	for c in _long_card.get_children():
		_long_card.remove_child(c)
		c.queue_free()
	_long_collect = null
	var ms = main.missions
	_long_card.visible = not ms.long.is_empty()
	if ms.long.is_empty():
		return
	var m: Dictionary = ms.long
	var done := bool(m["done"])
	var tex := Art.tex("missions_card_done") if done else Art.tex("missions_card")
	if tex:
		_long_card.add_child(_card_rect(tex, _long_card.size))
	else:
		_long_card.add_child(_panel(Rect2(Vector2.ZERO, _long_card.size), Color(CREAM, 0.96), INK, 7, 44))
	# Icon: the diamond on the throwable plate, in the icon frame
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(34, 50)
	icon.size = Vector2(190, 190)
	_long_card.add_child(icon)
	var plate := Art.tex("missions_icon_plate")
	if plate:
		icon.add_child(_tex_rect(plate, Rect2(Vector2.ZERO, icon.size)))
	var gem: Control = main._diamond_icon(120)
	gem.position = (icon.size - gem.size) / 2.0
	icon.add_child(gem)
	_icon_frame(icon, icon.size)

	var txt: Label = main._label(46, PANEL_TEXT, false)
	txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.set("max_lines", 2)
	txt.text = Missions.long_text(m)
	txt.position = Vector2(250, 34)
	txt.size = Vector2(500, 160)
	_long_card.add_child(txt)
	_shrink_lines(txt, 500.0, 2)

	var frac := 1.0 if done else clampf(float(m["have"]) / maxf(1.0, float(m["target"])), 0.0, 1.0)
	var bar := Rect2(250, 208, 320, 40)
	var back_tex := Art.tex("missions_bar_back")
	var fill_tex := Art.tex("missions_bar_fill_green" if done else "missions_bar_fill_gold")
	if back_tex and fill_tex:
		_long_card.add_child(_bar_piece(back_tex, bar.position, bar.size.x))
		if frac > 0.0:
			_long_card.add_child(_bar_piece(fill_tex, bar.position, maxf(52.0, bar.size.x * frac), GREEN if done else GOLD))
	var prog: Label = main._label(34, PANEL_TEXT, false)
	prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	prog.text = Missions.progress_text(m)
	prog.position = Vector2(584, 204)
	prog.size = Vector2(330, 48)
	prog.visible = not done
	_long_card.add_child(prog)
	_shrink_to_fit(prog, 330.0)

	# Reward: the diamond and +3, top right
	var d: Control = main._diamond_icon(64)
	d.position = Vector2(764, 34)
	_long_card.add_child(d)
	var g: Label = main._label(48, Color("#3a8fb7"), false)
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	g.text = Num.plus(Missions.LONG_DIAMONDS)
	g.position = Vector2(834, 28)
	g.size = Vector2(92, 76)
	_long_card.add_child(g)
	if ms.can_collect_long():
		var cb := _pill_button("COLLECT", Vector2(170, 104), "missions_button_collect")
		cb.position = Vector2(752, 146)
		_long_card.add_child(cb)
		_long_collect = cb
	elif done:
		var check := Art.tex("missions_check")
		if check:
			_long_card.add_child(_tex_rect(check, Rect2(808, 134, 114, 114)))


## The card art drawn as a nine-patch from a smaller copy, so its rim stays thin (about 19 px at
## the shown size, the art's own rim would be 26-31 px) and the buttons and numbers on the right
## keep clear of it
const CARD_ART_SCALE := 0.36
const CARD_ART_MARGIN := 30
var _card_cache := {}
func _card_rect(tex: Texture2D, sz: Vector2) -> Control:
	if tex.resource_path.get_file().begins_with("kit_"):
		# UI kit card (pack 44): drawn at its own scale, its rim stays thin by design
		var k := NinePatchRect.new()
		k.texture = tex
		k.patch_margin_left = 60
		k.patch_margin_top = 60
		k.patch_margin_right = 60
		k.patch_margin_bottom = 60
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		k.size = sz
		return k
	var small: Texture2D = _card_cache.get(tex)
	if small == null:
		var img := tex.get_image()
		if img == null:
			return _tex_rect(tex, Rect2(Vector2.ZERO, sz))
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		img.resize(int(img.get_width() * CARD_ART_SCALE), int(img.get_height() * CARD_ART_SCALE), Image.INTERPOLATE_LANCZOS)
		small = ImageTexture.create_from_image(img)
		_card_cache[tex] = small
	var n := NinePatchRect.new()
	n.texture = small
	n.patch_margin_left = CARD_ART_MARGIN
	n.patch_margin_right = CARD_ART_MARGIN
	n.patch_margin_top = CARD_ART_MARGIN
	n.patch_margin_bottom = CARD_ART_MARGIN
	n.position = Vector2.ZERO
	n.size = sz
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


## A small button with one word on it (missions_button_collect: green, a coin on its top-right
## corner; falls back to the SWAP button's art)
func _pill_button(word: String, sz: Vector2, art_id := "missions_button_swap") -> Control:
	var b := Control.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size = sz
	b.pivot_offset = sz / 2.0
	var tex := Art.tex(art_id)
	if tex == null:
		tex = Art.tex("missions_button_swap")
	if Art.has("kit_button_primary"):
		b.add_child(main.kit_button("primary" if art_id == "missions_button_collect" else "secondary", "", sz.x, sz.y))
	elif tex:
		b.add_child(_tex_rect(tex, Rect2(Vector2.ZERO, sz)))
	else:
		var p := _panel(Rect2(Vector2.ZERO, sz), TEAL, INK, 6, 30)
		(p.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 12
		b.add_child(p)
	var l: Label = main._label(34, Color.WHITE)
	l.text = word
	l.position = Vector2(0, -4)
	l.size = sz
	b.add_child(l)
	_shrink_to_fit(l, sz.x - 26.0)
	if art_id == "missions_button_collect" and Art.tex(art_id) and not Art.has("kit_button_primary"):
		# The button's body sits a little lower (the coin rides on its top-right corner)
		l.position = Vector2(-4, 6)
		_shrink_to_fit(l, sz.x - 34.0)
	return b


## One piece of the progress bar (720x80 art, shown at half size): its 40 px round ends stay
## as drawn and the middle stretches to the width asked for
func _bar_piece(tex: Texture2D, pos: Vector2, w: float, tint := Color.WHITE) -> NinePatchRect:
	if tex.resource_path.get_file().begins_with("kit_"):
		# UI kit bar (600x48): round ends kept, drawn at 40/48 scale; the fill is tinted
		var kb := NinePatchRect.new()
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kb.texture = tex
		kb.patch_margin_left = 24
		kb.patch_margin_right = 24
		var ks := 40.0 / 48.0
		kb.position = pos
		kb.size = Vector2(w / ks, 48.0)
		kb.scale = Vector2(ks, ks)
		kb.self_modulate = tint
		return kb
	var n := NinePatchRect.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.texture = tex
	n.patch_margin_left = 40
	n.patch_margin_right = 40
	n.position = pos
	n.size = Vector2(w * 2.0, 80.0)
	n.scale = Vector2(0.5, 0.5)
	return n


func _icon(m: Dictionary, r: Rect2) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = r.position
	holder.size = r.size
	if String(m["map"]) != "":
		# The map's own picture in a rounded window
		var pic := Panel.new()
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.WHITE
		sb.set_corner_radius_all(34)
		pic.add_theme_stylebox_override("panel", sb)
		pic.size = r.size
		holder.add_child(pic)
		for t in Themes.all():
			if t["id"] == m["map"]:
				main._fill_map_picture(pic, t)
		_icon_frame(holder, r.size)
	elif String(m["thr"]) != "":
		var plate := Art.tex("missions_icon_plate")
		if plate:
			holder.add_child(_tex_rect(plate, Rect2(Vector2.ZERO, r.size)))
		else:
			holder.add_child(_panel(Rect2(Vector2.ZERO, r.size), Color(TEAL, 0.35), INK, 0, 34))
		var tex: Texture2D = Art.tex(String(m["thr"]))
		if tex:
			holder.add_child(_tex_rect_fit(tex, Rect2(r.size * 0.14, r.size * 0.72)))
		_icon_frame(holder, r.size)
	else:
		var tex := Art.tex("missions_icon_general")
		if tex:
			holder.add_child(_tex_rect_fit(tex, Rect2(Vector2.ZERO, r.size)))
		else:
			# Placeholder: a little flag on a round plate
			var d := Control.new()
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			d.size = r.size
			d.draw.connect(func() -> void:
				var o := d.size / 2.0
				d.draw_circle(o, d.size.x * 0.46, INK)
				d.draw_circle(o, d.size.x * 0.42, Color("#e76f51"))
				d.draw_line(o + Vector2(-22, 50), o + Vector2(-22, -52), CREAM, 9.0, true)
				d.draw_colored_polygon(PackedVector2Array([o + Vector2(-18, -52), o + Vector2(44, -32), o + Vector2(-18, -10)]), CREAM))
			holder.add_child(d)
	return holder


## The frame over a mission icon (missions_icon_frame: transparent window, teal trim)
func _icon_frame(holder: Control, sz: Vector2) -> void:
	var f := Art.tex("missions_icon_frame")
	if f:
		holder.add_child(_tex_rect(f, Rect2(Vector2.ZERO, sz)))
	else:
		holder.add_child(_panel(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, 0), INK, 6, 34))


## The rank badge: one picture per title (missions_rank_<title>, e.g. missions_rank_wave_rider),
## the rank number on top of it. Placeholder: a plain gold disc.
func _badge_placeholder() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size = Vector2(BADGE, BADGE)
	c.add_child(pic)
	c.set_meta("pic", pic)
	c.draw.connect(func() -> void:
		if pic.texture:
			return
		var o := Vector2(BADGE, BADGE) / 2.0
		c.draw_circle(o, 72, INK)
		c.draw_circle(o, 64, GOLD)
		c.draw_circle(o, 50, Color("#f5bd4a")))
	var n: Label = main._label(60, Color.WHITE)
	n.position = Vector2(0, 0)
	n.size = Vector2(BADGE, BADGE)
	c.add_child(n)
	c.set_meta("num", n)
	return c


func _dot() -> Control:
	var d := Control.new()
	d.custom_minimum_size = Vector2(46, 46)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.set_meta("on", false)
	var full := Art.tex("ui_dot_full")
	var empty := Art.tex("ui_dot_empty")
	d.draw.connect(func() -> void:
		var on := bool(d.get_meta("on"))
		var t: Texture2D = full if on else empty
		if t:
			d.draw_texture_rect(t, Rect2(Vector2.ZERO, d.size), false)
		else:
			d.draw_circle(d.size / 2.0, 20, INK)
			d.draw_circle(d.size / 2.0, 15, GOLD if on else Color(1, 1, 1, 0.6)))
	return d


func _hit(c: Control, pos: Vector2) -> bool:
	return c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


## Taps act on release: back closes, SWAP swaps (if the gold is there)
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.index != 0:
		return
	# Only a finger that went down while this screen was up may press its buttons on release: the
	# tap that opened the screen (the menu acts on press) lifts on this screen, and the MISSIONS menu
	# button sits right under this screen's BACK, so that release used to close it straight away
	if t.pressed:
		_armed = true
		return
	if not _armed:
		return
	_armed = false
	get_viewport().set_input_as_handled()
	var pos := t.position
	if _hit(_back, pos):
		main._press(_back)
		closed.emit()
		return
	for i in _collects.size():
		if _hit(_collects[i], pos):
			main._press(_collects[i])
			main._collect_mission(i, _collects[i])
			return
	if _hit(_long_collect, pos):
		main._press(_long_collect)
		main._collect_mission(-2, _long_collect)
		return
	if _hit(_bonus_collect, pos):
		main._press(_bonus_collect)
		main._collect_mission(-1, _bonus_collect)
		return
	for i in _swaps.size():
		if _hit(_swaps[i], pos):
			main._try_swap_mission(i, _swaps[i])
			return


## A small "no" shake on a button (not enough gold)
func shake(c: Control) -> void:
	var x := c.position.x
	var tw := create_tween()
	for k in [14.0, -12.0, 8.0, -4.0, 0.0]:
		tw.tween_property(c, "position:x", x + k, 0.05)


## A swapped card pops in
func pop(i: int) -> void:
	var c: Control = _cards[i]
	c.scale = Vector2(0.85, 0.85)
	create_tween().tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _panel(r: Rect2, fill: Color, border: Color, bw: int, radius: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _tex_rect(t: Texture2D, r: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = r.position
	tr.size = r.size
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _tex_rect_fit(t: Texture2D, r: Rect2) -> TextureRect:
	var tr := _tex_rect(t, r)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return tr


func _shrink_to_fit(l: Label, w: float) -> void:
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	while fs > 24 and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 2
	l.add_theme_font_size_override("font_size", fs)


## Shrinks a wrapping label until its text fits in `lines` lines of width w
func _shrink_lines(l: Label, w: float, lines: int) -> void:
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	while fs > 28 and font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y > fs * 1.25 * lines:
		fs -= 2
	l.add_theme_font_size_override("font_size", fs)
