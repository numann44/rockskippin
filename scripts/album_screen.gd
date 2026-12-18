extends Control
## The creature album screen: one page per map (swipe left/right or the arrows), each a scrolling
## grid of small cards grouped by rarity, Legendary first. A found creature's card shows its picture;
## one not found yet shows the card back with a dark silhouette (or "?" while its art is missing).
## Tapping a card opens it big: picture, name, rarity, three made-up traits and its SEEN count.
##
## Art (all optional, plain placeholders until it arrives; prompts in album pack 01-album-ui.md):
##   card_frame_common / _rare / _epic / _legendary  700x1000, transparent picture window
##   card_back, badge_<tier>, trait_<trait>, card_bg_<map> (620x560), ui_button_album (menu)
##   ui_dot_full / ui_dot_empty (already in the game) for the trait dots

signal closed

const Num := preload("res://scripts/num.gd")
const Album := preload("res://scripts/album.gd")
const Art := preload("res://scripts/art.gd")
const Themes := preload("res://scripts/themes.gd")

const INK := Color("#2b2235")
## NEW cards' border and tag (the menu mark's red)
const NEW_RED := Color("#e63946")
const PANEL_TEXT := Color("#5a3d2b")
const CREAM := Color("#f7e4c3")
const CARD := Vector2(700, 1000)
const WINDOW := Rect2(40, 40, 620, 560)
const LIQUID_Y := 400.0
const SMALL := 0.33
const COLS := 4
const GAP := 22.0
const SWIPE := 110.0
const TIER_NAMES := {"legendary": "LEGENDARY", "epic": "EPIC", "rare": "RARE", "common": "COMMON"}

## main.gd, for its label/button helpers and the album data
var main: Node
var page := 0
var _box: Control
var _title: Label
var _count: Label
var _prev: Control
var _next: Control
var _back: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _big: Control
## The grid card whose big view is open
var _big_holder: Control
## COLLECT buttons of this page's rarity rewards: [button, tier]
var _collects: Array = []
## Set-complete stamp next to the count (album_stamp_complete), only on a finished map page
var _stamp: TextureRect
var _dots: Array = []
var _down := false
var _down_at := Vector2.ZERO
var _moved := false


## How far the album's header (title, map name, arrows, dots) sits under the shared counter row
const HEAD_DROP := 110.0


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
	main._anchor(_box, Vector4(0.5, 0, 0.5, 1), Vector4(-540, 0, 540, 0))
	add_child(_box)
	# The whole top part sits a little lower than the screen edge (main.top_pad)
	var pad: float = main.top_pad()
	# The back button stays on the counter row; everything else starts under that row (as on
	# DAILY and WORLDS), so the diamond + gold counter never runs into the ALBUM title
	var bpad := pad
	pad += HEAD_DROP
	var title: Label = main._label(84, Color.WHITE)
	title.text = "ALBUM"
	main._anchor(title, Vector4(0, 0, 1, 0), Vector4(0, 50 + pad, 0, 160 + pad))
	_box.add_child(title)
	_title = main._label(58, Color.WHITE)
	main._anchor(_title, Vector4(0, 0, 1, 0), Vector4(140, 170 + pad, -140, 250 + pad))
	_box.add_child(_title)
	_count = main._label(40, Color(1, 1, 1, 0.85))
	main._anchor(_count, Vector4(0, 0, 1, 0), Vector4(140, 245 + pad, -140, 300 + pad))
	_box.add_child(_count)
	_prev = main._button("ui_button_next", "<", 100)
	if _prev is TextureRect:
		(_prev as TextureRect).flip_h = true
	main._anchor(_prev, Vector4(0, 0, 0, 0), Vector4(30, 180 + pad, 130, 280 + pad))
	_box.add_child(_prev)
	_next = main._button("ui_button_next", ">", 100)
	main._anchor(_next, Vector4(1, 0, 1, 0), Vector4(-130, 180 + pad, -30, 280 + pad))
	_box.add_child(_next)
	var stamp_tex := Art.tex("album_stamp_complete")
	if stamp_tex:
		_stamp = TextureRect.new()
		_stamp.texture = stamp_tex
		_stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stamp.rotation = 0.12
		main._anchor(_stamp, Vector4(1, 0, 1, 0), Vector4(-290, 150 + pad, -150, 290 + pad))
		_box.add_child(_stamp)
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 18)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._anchor(dots, Vector4(0, 0, 1, 0), Vector4(0, 305 + pad, 0, 335 + pad))
	_box.add_child(dots)
	for i in Themes.all().size():
		var d := Control.new()
		d.custom_minimum_size = Vector2(22, 22)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.set_meta("on", false)
		d.draw.connect(func() -> void:
			var on := bool(d.get_meta("on"))
			var r := 11.0 if on else 7.0
			d.draw_circle(d.size / 2.0, r + 3.0, INK)
			var col := Color("#ffd166") if on else Color(1, 1, 1, 0.7)
			if not on and bool(d.get_meta("new", false)):
				col = NEW_RED
			d.draw_circle(d.size / 2.0, r, col))
		dots.add_child(d)
		_dots.append(d)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	main._anchor(_scroll, Vector4(0, 0, 1, 1), Vector4(30, 355 + pad, -30, -20.0 - main.bottom_pad()))
	_box.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 14)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_list)
	var has_back := Art.tex("ui_button_back") != null
	_back = main._button("ui_button_back" if has_back else "ui_button_next", "<", 120)
	if _back is TextureRect and not has_back:
		(_back as TextureRect).flip_h = true
	main._anchor(_back, Vector4(0, 0, 0, 0), Vector4(30, 40 + bpad, 150, 160 + bpad))
	add_child(_back)
	_big = Control.new()
	_big.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big.mouse_filter = Control.MOUSE_FILTER_STOP
	_big.visible = false
	add_child(_big)


## Opens on a map's page; when that map has no NEW creatures but another one has, on the map of
## the most recent NEW find. The page scrolls to its NEW cards.
func open(map_id: String) -> void:
	var maps := Themes.all()
	for i in maps.size():
		if maps[i]["id"] == map_id:
			page = i
	if main.album.fresh_on(map_id).is_empty():
		var latest: String = main.album.latest_fresh_map()
		for i in maps.size():
			if maps[i]["id"] == latest:
				page = i
	_big.visible = false
	# Start every picture of the page loading at once on background threads before the cards ask
	# for them one by one: they decode in parallel instead of one after another
	_prefetch_pages()
	_fill()


## The album rewards, shown in advance (pack 40, laid out as album_rewards_preview.png; x in list
## space = screen x - 30). With tier "": the COMPLETE ALBUM plate at the top of the page (chest,
## heading, the whole album's bar, a wide tag with gold + diamonds, COLLECT or a tick). Otherwise
## the row under a rarity's heading: its bar, a tag with its gold, COLLECT or a tick. A tag is dim
## until its reward can be taken and again once taken.
func _tier_reward_row(map_id: String, tier: String) -> Control:
	var whole := tier == ""
	var p: Vector2i
	var paid: bool
	var ready: bool
	var g := 0
	var dn := 0
	if whole:
		p = Vector2i(main.album.found_count(map_id), Album.of_map(map_id).size())
		paid = main.album.sets_paid.has(map_id)
		ready = main.album.can_collect_map(map_id)
		g = Album.MAP_GOLD
		dn = Album.MAP_DIAMONDS
	else:
		p = main.album.tier_progress(map_id, tier)
		paid = main.album.tier_paid(map_id, tier)
		ready = main.album.can_collect_tier(map_id, tier)
		g = int(Album.TIER_GOLD[tier])
		dn = int(Album.TIER_DIAMONDS[tier])
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(0, 236 if whole else 100)
	# Layout (list space): bar, tag, button, tick
	var bar := Rect2(213, 108, 177, 40) if whole else Rect2(45, 30, 390, 40)
	var tag_r := Rect2(410, 92, 336, 80) if whole else Rect2(445, 5, 285, 95)
	var btn_r := Rect2(758, 42, 224, 100) if whole else Rect2(758, 0, 224, 100)
	var tick_r := Rect2(822, 46, 92, 92) if whole else Rect2(826, 6, 88, 88)
	# Nothing to take and nothing taken yet (no COLLECT, no tick): the tag moves to the right end
	# and the bar grows into the room, so the row has no empty right half (user, 2026-12-16)
	var side := ready or paid
	if not side:
		tag_r.position.x = (975.0 if whole else 982.0) - tag_r.size.x
		bar.size.x = tag_r.position.x - 24.0 - bar.position.x
	if whole:
		var plate := Art.tex("album_complete_plate")
		if plate:
			row.add_child(_tex(plate, Rect2(20, 6, 980, 216)))
		var prize := Art.tex("album_complete_prize")
		if prize:
			row.add_child(_tex(prize, Rect2(31, 40, 160, 160)))
		var head: Label = main._label(52, Color.WHITE)
		head.text = "COMPLETE ALBUM"
		# The prize tag sits right under the words' baseline
		head.set("ink_down", 0.04)
		head.set("lift_room", 10.0)
		head.position = Vector2(200, 34)
		head.size = Vector2((560.0 if side else 775.0), 70)
		row.add_child(head)
	var back_tex := Art.tex("album_tier_bar_back")
	if back_tex == null:
		back_tex = Art.tex("missions_bar_back")
	var fill_tex := Art.tex("album_tier_bar_fill_" + ("legendary" if whole else tier))
	if fill_tex == null:
		fill_tex = Art.tex("missions_bar_fill_gold")
	if back_tex:
		row.add_child(main.missions_root._bar_piece(back_tex, bar.position, bar.size.x))
	if fill_tex and p.x > 0:
		var frac := clampf(float(p.x) / float(maxi(p.y, 1)), 0.0, 1.0)
		row.add_child(main.missions_root._bar_piece(fill_tex, bar.position, maxf(52.0, bar.size.x * frac)))
	# The tag: the game's coin and gold, and the diamond and diamonds when it pays any
	var tag := Control.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = tag_r.position
	tag.size = tag_r.size
	row.add_child(tag)
	var tag_tex := Art.tex("album_reward_tag_wide" if whole else "album_reward_tag")
	if tag_tex:
		tag.add_child(_tex(tag_tex, Rect2(Vector2.ZERO, tag_r.size)))
	var fs := 46 if whole else 54
	var icon := 46.0 if whole else 54.0
	var font: Font = main._label(fs, INK, false).get_theme_font("font")
	var gt := _thousands(g)
	var w_g := icon + 6.0 + font.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var dt := str(dn)
	var w_d := 0.0
	if dn > 0:
		w_d = 14.0 + icon + 4.0 + font.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := (tag_r.size.x - w_g - w_d) / 2.0
	var cy := tag_r.size.y / 2.0
	var coin: Control = main._coin_icon(icon)
	coin.position = Vector2(x, cy - icon / 2.0)
	tag.add_child(coin)
	tag.add_child(_num(gt, fs, Vector2(x + icon + 6.0, cy)))
	if dn > 0:
		var dx := x + w_g + 14.0
		var d: Control = main._diamond_icon(icon)
		d.position = Vector2(dx, cy - icon / 2.0)
		tag.add_child(d)
		tag.add_child(_num(dt, fs, Vector2(dx + icon + 4.0, cy)))
	if not ready:
		tag.modulate = Color(0.78, 0.76, 0.76, 0.9)
	if ready:
		var b: Control = main.missions_root._pill_button("COLLECT", btn_r.size, "missions_button_collect")
		b.position = btn_r.position
		row.add_child(b)
		_collects.append([b, tier])
	elif paid:
		var tick_tex := Art.tex("album_tier_done")
		if tick_tex == null:
			tick_tex = Art.tex("missions_check")
		if tick_tex:
			row.add_child(_tex(tick_tex, tick_r))
	return row


func _tex(t: Texture2D, r: Rect2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = r.position
	tr.size = r.size
	return tr


## A dark number on a reward tag, its left edge at x, centred on y
func _num(text: String, fs: int, at: Vector2) -> Label:
	var l: Label = main._label(fs, INK, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.text = text
	l.position = Vector2(at.x, at.y - fs * 0.75)
	l.size = Vector2(200, fs * 1.5)
	return l


static func _thousands(n: int) -> String:
	return Num.fmt(n)


func _collect_at(pos: Vector2) -> bool:
	for c in _collects:
		if _hit(c[0], pos) and _hit(_scroll, pos):
			main._press(c[0])
			main._collect_album_tier(String(Themes.all()[page]["id"]), String(c[1]), c[0])
			return true
	return false


## Rebuilds the page (after its album gold was collected) and keeps the scroll where it was
func refill_keep_scroll() -> void:
	var at := _scroll.scroll_vertical
	_fill()
	_scroll.set_deferred("scroll_vertical", at)


func _go(step: int) -> void:
	# Goes round: right on the last map brings the first, left on the first the last
	var n := Themes.all().size()
	var to := posmod(page + step, n)
	if to == page:
		return
	_leave_page()
	page = to
	main._play("click", 1.15, -4.0)
	_fill()
	_list.position.x = 160.0 * step
	_list.modulate.a = 0.3
	var tw := create_tween()
	tw.tween_property(_list, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_list, "modulate:a", 1.0, 0.18)


func _fill() -> void:
	var t: Dictionary = Themes.all()[page]
	var map_id := String(t["id"])
	_title.text = String(t["name"])
	var all := Album.of_map(map_id)
	var done: int = main.album.found_count(map_id)
	_count.text = Loc.ltr("%d / %d" % [done, all.size()])
	if _stamp:
		_stamp.visible = done >= all.size()
	var maps := Themes.all()
	for i in _dots.size():
		_dots[i].set_meta("on", i == page)
		_dots[i].set_meta("new", not main.album.fresh_on(String(maps[i]["id"])).is_empty())
		_dots[i].queue_redraw()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var news := []
	_collects.clear()
	# The whole map's reward first, shown in advance
	_list.add_child(_tier_reward_row(map_id, ""))
	for tier in ["legendary", "epic", "rare", "common"]:
		var entries := Album.of_map(map_id, "", tier)
		if entries.is_empty():
			continue
		var found := 0
		for e in entries:
			if main.album.is_found(String(e["id"])):
				found += 1
		var head: Label = main._label(42, Album.COLOR[tier])
		head.text = "%s  %d/%d" % [Loc.t(TIER_NAMES[tier]), found, entries.size()]
		head.custom_minimum_size = Vector2(0, 70)
		_list.add_child(head)
		_list.add_child(_tier_reward_row(map_id, tier))
		var grid := GridContainer.new()
		grid.columns = COLS
		grid.add_theme_constant_override("h_separation", int(GAP))
		grid.add_theme_constant_override("v_separation", int(GAP))
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.mouse_filter = Control.MOUSE_FILTER_PASS
		_list.add_child(grid)
		for e in entries:
			var holder := Control.new()
			holder.custom_minimum_size = CARD * SMALL
			holder.mouse_filter = Control.MOUSE_FILTER_PASS
			var card := make_card(e, false)
			card.scale = Vector2(SMALL, SMALL)
			holder.add_child(card)
			holder.set_meta("entry", e)
			grid.add_child(holder)
			if main.album.is_fresh(String(e["id"])):
				_mark_new(holder)
				news.append(holder)
	_scroll.scroll_vertical = 0
	_prefetch_pages()
	if not news.is_empty():
		_scroll_to_new.call_deferred(news)


## Scrolls the page so the NEW cards are in view (user, 2026-12-10): one NEW card comes to the
## middle of the screen; several are framed together, centred; when they do not all fit, the view
## goes to the stretch that shows the most of them. Smooth, clamped to the page's ends.
func _scroll_to_new(news: Array) -> void:
	await get_tree().process_frame
	var spans := []
	for h in news:
		if is_instance_valid(h):
			var top: float = (h as Control).global_position.y - _list.global_position.y
			spans.append(Vector2(top - 20.0, top + (h as Control).size.y + 10.0))
	if spans.is_empty():
		return
	var view: float = _scroll.size.y
	# The run of NEW cards (top to bottom) that fits in one screen and holds the most of them
	var best := Vector2(spans[0].x, spans[0].y)
	var best_n := 0
	for i in spans.size():
		var n := 0
		var bottom: float = spans[i].y
		for j in range(i, spans.size()):
			if spans[j].y - spans[i].x > view:
				break
			n += 1
			bottom = maxf(bottom, spans[j].y)
		if n > best_n:
			best_n = n
			best = Vector2(spans[i].x, bottom)
	var to := (best.x + best.y) / 2.0 - view / 2.0
	var most := maxf(_list.size.y - view, 0.0)
	to = clampf(to, 0.0, most)
	if absf(to - _scroll.scroll_vertical) < 4.0:
		return
	var tw := create_tween()
	tw.tween_property(_scroll, "scroll_vertical", int(to), 0.5).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A found creature not looked at yet: a red frame round the card and a small NEW tag on its top
## right corner. Art: album_new_frame (760x1060 round a 700x1000 card) and album_new_tag (280x120);
## drawn in the menu mark's red until they arrive.
func _mark_new(holder: Control) -> void:
	var sz := holder.custom_minimum_size
	var frame_tex := Art.tex("album_new_frame")
	var ring: Control
	if frame_tex:
		ring = _tex_rect(frame_tex, Rect2(Vector2(-30, -30) * SMALL, Vector2(760, 1060) * SMALL))
	else:
		ring = _panel(Rect2(Vector2(-5, -5), sz + Vector2(10, 10)), Color(0, 0, 0, 0), NEW_RED, 7, 22)
	ring.set_meta("new_mark", true)
	holder.add_child(ring)
	var tag_r := Rect2(Vector2(sz.x - 86, -17), Vector2(98, 42))
	var tag_tex := Art.tex("album_new_tag")
	var blank := Art.tex("album_new_tag_blank") if Loc.lang != "en" else null
	if blank:
		# Other languages: the tag without its word (art pack 51), the word written in the game font
		var bt := _tex_rect(blank, tag_r)
		bt.set_meta("new_mark", true)
		holder.add_child(bt)
		var wl: Label = main._label(28, Color.WHITE, true, INK)
		wl.text = "NEW"
		wl.add_theme_constant_override("outline_size", 7)
		# English shows the word baked in the picture: this label has no English twin
		wl.set_meta("i18n_extra", true)
		wl.position = Vector2(9, 1)
		wl.size = tag_r.size - Vector2(18, 4)
		bt.add_child(wl)
		return
	if tag_tex:
		var t := _tex_rect(tag_tex, tag_r)
		t.set_meta("new_mark", true)
		holder.add_child(t)
		return
	var tag := _panel(tag_r, NEW_RED, INK, 4, 21)
	tag.set_meta("new_mark", true)
	holder.add_child(tag)
	var l: Label = main._label(26, Color.WHITE, false)
	l.text = "NEW"
	l.position = Vector2.ZERO
	l.size = tag.size
	tag.add_child(l)


## The big card of a NEW creature was looked at and closed (user, 2026-12-12): its NEW frame and
## tag go away at once, and its map's page dot and the menu mark follow
func _seen_big() -> void:
	var h := _big_holder
	_big_holder = null
	if h == null or not is_instance_valid(h):
		return
	var id := String((h.get_meta("entry") as Dictionary)["id"])
	if not main.album.seen_one(id):
		return
	for c in h.get_children():
		if c.has_meta("new_mark"):
			c.queue_free()
	var maps := Themes.all()
	for i in _dots.size():
		_dots[i].set_meta("new", not main.album.fresh_on(String(maps[i]["id"])).is_empty())
		_dots[i].queue_redraw()
	main._save()


## Leaving a page (another map or out of the album): its NEW creatures have been seen
func _leave_page() -> void:
	var map_id := String(Themes.all()[page]["id"])
	if main.album.seen_page(map_id):
		main._save()


## Loads the creature pictures of the pages next to this one on background threads, so flipping a
## page only shows pictures that are already in memory (no freeze while they decode).
func _prefetch_pages() -> void:
	var ids := []
	var maps := Themes.all()
	for p in [page, page + 1, page - 1]:
		var map_id := String(maps[posmod(p, maps.size())]["id"])
		ids.append("card_bg_" + map_id)
		for e in Album.of_map(map_id):
			var id := String(e["id"])
			if Album.has_art(id):
				ids.append(id)
	Art.prefetch(ids, "album")


## Lets go of the pages' pictures once the album is closed (they are not needed in a run)
func release() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	Art.prefetch([], "album")


## A card for a roster entry, 700x1000. big: the full card with traits and SEEN.
func make_card(e: Dictionary, big: bool) -> Control:
	var id := String(e["id"])
	var tier := String(e["tier"])
	var found: bool = main.album.is_found(id)
	var card := Control.new()
	card.size = CARD
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not found:
		_add_back(card, id)
		return card
	# Under the frame: the placeholder body, the map backdrop and the creature in the window
	var frame_tex := Art.tex("card_frame_" + tier)
	if frame_tex == null:
		card.add_child(_panel(Rect2(Vector2.ZERO, CARD), CREAM, Album.COLOR[tier], 18, 48))
	card.add_child(_backdrop(String(e["map"])))
	var pic := _creature(id, String(e["kind"]))
	if pic:
		card.add_child(pic)
	if frame_tex:
		var f := _tex_rect(frame_tex, Rect2(Vector2.ZERO, CARD))
		card.add_child(f)
	else:
		card.add_child(_panel(WINDOW, Color(0, 0, 0, 0), INK, 6, 28))
	card.add_child(_badge(tier))
	var name_l: Label = main._label(58 if big else 72, PANEL_TEXT, false)
	name_l.text = String(e["name"])
	name_l.position = Vector2(20, 660)
	name_l.size = Vector2(CARD.x - 40, 90)
	name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_l.clip_text = false
	card.add_child(name_l)
	_shrink_to_fit(name_l, CARD.x - 60)
	if big:
		_add_info(card, e)
	else:
		name_l.position.y = 700
	return card


func _add_back(card: Control, id: String) -> void:
	var back_tex := Art.tex("card_back")
	if back_tex:
		card.add_child(_tex_rect(back_tex, Rect2(Vector2.ZERO, CARD)))
	else:
		card.add_child(_panel(Rect2(Vector2.ZERO, CARD), Color("#5bb8b0"), INK, 8, 48))
		card.add_child(_panel(Rect2(90, 170, 520, 520), Color("#3f8f88"), Color("#3f8f88"), 0, 260))
	var e := Album.entry(id)
	var tex := Art.tex(id) if Album.has_art(id) else null
	if tex:
		var sil := _creature(id, String(e["kind"]))
		sil.modulate = Color(0.13, 0.1, 0.2, 0.9)
		card.add_child(sil)
	else:
		var q: Label = main._label(260, Color(1, 1, 1, 0.55), false)
		q.text = "?"
		q.position = Vector2(90, 170)
		q.size = Vector2(520, 520)
		card.add_child(q)
	var n: Label = main._label(72, Color(1, 1, 1, 0.8), false)
	n.text = "???"
	n.position = Vector2(20, 760)
	n.size = Vector2(CARD.x - 40, 120)
	card.add_child(n)


## The map's little scene behind a creature: card_bg_<map>, else its sky and liquid colors
func _backdrop(map_id: String) -> Control:
	var tex := Art.tex("card_bg_" + map_id)
	if tex:
		return _tex_rect(tex, WINDOW)
	var t: Dictionary = {}
	for m in Themes.all():
		if m["id"] == map_id:
			t = m
	var c := Control.new()
	c.position = WINDOW.position
	c.size = WINDOW.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var liquid: Color = t.get("liquid", Color("#62a6ae"))
	var foam: Color = t.get("foam", Color.WHITE)
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(WINDOW.size.x, LIQUID_Y)), liquid.lightened(0.5).lerp(foam, 0.3))
		c.draw_rect(Rect2(0, LIQUID_Y, WINDOW.size.x, WINDOW.size.y - LIQUID_Y), liquid)
		c.draw_line(Vector2(0, LIQUID_Y), Vector2(WINDOW.size.x, LIQUID_Y), foam, 6.0))
	return c


## The creature's idle art in the picture window: LONG ones sit on the liquid line, QUICK ones above it
func _creature(id: String, kind: String) -> Control:
	var tex := Art.tex(id)
	if tex == null:
		return null
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	if kind == "long":
		# 640x480 canvas, waterline at y = 400
		var k := 0.92 * 640.0 / maxf(1.0, w)
		r.size = Vector2(w, h) * k
		r.position = Vector2(WINDOW.position.x + (WINDOW.size.x - r.size.x) / 2.0, WINDOW.position.y + LIQUID_Y - 400.0 * k * (h / 480.0))
	else:
		# 640x720 canvas, the art lives in y = 120-480
		var k := 1.05 * 640.0 / maxf(1.0, w)
		r.size = Vector2(w, h) * k
		r.position = Vector2(WINDOW.position.x + (WINDOW.size.x - r.size.x) / 2.0, WINDOW.position.y + LIQUID_Y - 40.0 - 480.0 * k * (h / 720.0))
	# Keep it inside the window
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = WINDOW.position
	clip.size = WINDOW.size
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position -= WINDOW.position
	clip.add_child(r)
	return clip


func _badge(tier: String) -> Control:
	var tex := Art.tex("badge_" + tier)
	var rect := Rect2(Vector2(350, 600) - Vector2(70, 70), Vector2(140, 140))
	if tex:
		return _tex_rect(tex, rect)
	var c := Control.new()
	c.position = rect.position
	c.size = rect.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = Album.COLOR[tier]
	c.draw.connect(func() -> void:
		c.draw_circle(rect.size / 2.0, 58.0, INK)
		c.draw_circle(rect.size / 2.0, 50.0, col)
		c.draw_circle(rect.size / 2.0 + Vector2(-16, -16), 12.0, col.lightened(0.5)))
	return c


## Traits (made-up, flavor only) with 1-5 dots, and how many times it was seen
func _add_info(card: Control, e: Dictionary) -> void:
	# Drawn dots in the rarity color: the game's HUD dot art is white and vanishes on the cream card
	var tint: Color = Album.COLOR[String(e["tier"])]
	var y := 752.0
	for tr in e["traits"]:
		var name := String(tr[0])
		var v := int(tr[1])
		var icon := Art.tex("trait_" + name)
		if icon:
			card.add_child(_tex_rect(icon, Rect2(70, y, 54, 54)))
		var l: Label = main._label(40, PANEL_TEXT, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.text = name.to_upper()
		l.position = Vector2(140, y - 4)
		l.size = Vector2(260, 60)
		card.add_child(l)
		for i in 5:
			var r := Rect2(400 + i * 46, y + 10, 34, 34)
			var dot := Control.new()
			dot.position = r.position
			dot.size = r.size
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var on := i < v
			dot.draw.connect(func() -> void:
				# Filled: rarity color in a dark ring; empty: a faint hollow ring, so even the pale
				# legendary yellow reads clearly against an empty dot
				if on:
					dot.draw_circle(r.size / 2.0, 16.0, INK)
					dot.draw_circle(r.size / 2.0, 12.0, tint)
				else:
					dot.draw_circle(r.size / 2.0, 14.0, Color(INK, 0.35))
					dot.draw_circle(r.size / 2.0, 11.0, Color("#efdcbb")))
			card.add_child(dot)
		y += 56.0
	var seen: Label = main._label(38, Color(PANEL_TEXT, 0.8), false)
	seen.text = Loc.f("SEEN {n}", {"n": Num.fmt(int(main.album.seen.get(String(e["id"]), 0)))})
	seen.position = Vector2(20, 922)
	seen.size = Vector2(CARD.x - 40, 46)
	card.add_child(seen)


func _open_big(e: Dictionary) -> void:
	for c in _big.get_children():
		_big.remove_child(c)
		c.queue_free()
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.06, 0.12, 0.75)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(dim)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._anchor(holder, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-CARD.x / 2.0, -CARD.y / 2.0, CARD.x / 2.0, CARD.y / 2.0))
	_big.add_child(holder)
	var card := make_card(e, true)
	holder.add_child(card)
	# The card fills the room between the counter row and the bottom (centred there), as wide as the
	# screen allows: on short phones it no longer runs up into the counters
	var vp := get_viewport_rect().size
	var top: float = 56.0 + main.top_pad() + 90.0 + 30.0
	var bottom: float = vp.y - main.bottom_pad() - 40.0
	var k := minf(minf(1.35, (vp.x - 60.0) / CARD.x), (bottom - top) / CARD.y)
	holder.offset_top = (top + bottom) / 2.0 - vp.y / 2.0 - CARD.y / 2.0
	holder.offset_bottom = holder.offset_top + CARD.y
	holder.pivot_offset = CARD / 2.0
	holder.scale = Vector2(0.05, k * 0.9)
	_big.visible = true
	var tw := create_tween()
	tw.tween_property(holder, "scale", Vector2(k, k), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	main._play("click", 1.3, -4.0)


func _hit(c: Control, pos: Vector2) -> bool:
	return c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


## Taps act on release; a sideways drag turns the page, an up/down drag scrolls the grid
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).index != 0:
			return
		pos = event.position
		pressed = event.pressed
	elif event is InputEventScreenDrag:
		if (event as InputEventScreenDrag).index != 0 or not _down:
			return
		if event.position.distance_to(_down_at) > 24.0:
			_moved = true
		# Up/down drags scroll the grid
		var dr := event as InputEventScreenDrag
		if not _big.visible and absf(event.position.y - _down_at.y) > absf(event.position.x - _down_at.x):
			_scroll.scroll_vertical -= int(dr.relative.y)
		return
	else:
		return
	if pressed:
		_down = true
		_down_at = pos
		_moved = false
		return
	if not _down:
		return
	_down = false
	var d := pos - _down_at
	get_viewport().set_input_as_handled()
	if _big.visible:
		if not _moved:
			_big.visible = false
			_seen_big()
		return
	if absf(d.x) > SWIPE and absf(d.x) > absf(d.y) * 1.5:
		_go(-1 if d.x > 0 else 1)
		return
	if _moved:
		return
	if _hit(_back, pos):
		main._press(_back)
		_leave_page()
		release()
		closed.emit()
	elif _collect_at(pos):
		pass
	elif _hit(_prev, pos):
		_go(-1)
	elif _hit(_next, pos):
		_go(1)
	else:
		for grid in _list.get_children():
			if not grid is GridContainer:
				continue
			for h in grid.get_children():
				if _hit(h, pos) and _hit(_scroll, pos):
					var e: Dictionary = h.get_meta("entry")
					if main.album.is_found(String(e["id"])):
						_big_holder = h
						_open_big(e)
					else:
						main._play("click", 0.8, -6.0)
					return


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


func _shrink_to_fit(l: Label, w: float) -> void:
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	while fs > 26 and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 2
	l.add_theme_font_size_override("font_size", fs)
