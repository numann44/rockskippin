extends Control
## SHOP screen (PROTOTYPE: layout and behaviour only; the look comes later as one whole piece from
## the user's design tool, so every box here is a plain placeholder).
##
## Top to bottom:
##   NO ADS   one wide card: lifetime, removes the interstitials after game over (a tick once owned)
##   DIAMONDS a 3 x 2 grid: the FREE tile (watch an ad for +1, three dots = what is left today),
##            then the 5 packs for real money (diamonds + the store's price)
##   GOLD     3 bundles bought with diamonds (a second tap confirms: BUY?)
##   RESTORE  small text button (iOS requires it for NO ADS)
## Opens from the SHOP button on the menu and from a tap on the diamond + gold counter.
## Purchases go through store.gd (Google Play Billing; a stub on desktop) and the free diamond's
## ad through ads.gd. A pack or NO ADS the store cannot sell right now (offline, not reached yet)
## and the FREE button without a loaded ad are dimmed and do nothing.

signal closed

const Num := preload("res://scripts/num.gd")
const Shop := preload("res://scripts/shop.gd")
const Store := preload("res://scripts/store.gd")
const Ads := preload("res://scripts/ads.gd")
const Art := preload("res://scripts/art.gd")

const INK := Color("#2b2235")
const PANEL_TEXT := Color("#5a3d2b")
const BOX := Color("#efe4d2")
const GREEN := Color("#57cc99")
const TEAL := Color("#5bb8b0")
const GREY := Color("#9a9a9a")
const CREAM := Color("#f7e4c3")
const GOLD_LIGHT := Color("#f3d58a")
const AMOUNT_COLOR := Color("#4a3328")
## Layout from the design tool's shop_preview.png (pack 38), in a 1080x1920 box
## UI kit (pack 44) grid: the kit panel is drawn at KIT_PANEL_SCALE so its frame stays thin, and the
## cards sit inside its cream area with the same margin on both sides (no part wider than the panel)
const BOARD := Rect2(20, 253, 1040, 1533)
const TITLE_Y := 340.0
const NO_ADS_CARD := Rect2(102, 425, 876, 237)
const NO_ADS_BTN := Rect2(648, 474, 286, 103)
const TILE_X0 := 102.0
const TILE_STEP_X := 300.0
const ROW_Y := [679.0, 1021.0, 1363.0]
const TILE := Vector2(276, 317)
const GOLD_TILE_H := 298.0
## Inside a card
const TILE_BTN := Rect2(14, 212, 248, 89)
const GOLD_BTN := Rect2(14, 194, 248, 89)
const PILE := Vector2(216, 162)
const PILE_Y := 88.0
const GOLD_PILE_Y := 72.0
const AMOUNT_Y := 179.0
const GOLD_AMOUNT_Y := 162.0
const FREE_PLUS := Vector2(208, 93)
const FREE_DOTS := Vector2(138, 174)
const RESTORE_Y := 1715.0
## The board starts this far under the counter row's top (counter is 90 tall at 56 + top_pad)
const BOARD_UNDER_COUNTER := 120.0
## Space kept under the board
const BOTTOM_MARGIN := 70.0
## Extra height on tall phones (beyond the preview's board) is given to the board, at most this
## much; each row moves down by its share of it, so the gaps between rows open evenly. On very tall
## phones what is left is split above/below the board
const MAX_EXTRA := 220.0
## Of the height left after that, this share goes above the board (the rest stays under it)
const LEFTOVER_ABOVE := 0.3
## NO ADS, diamond row 1, diamond row 2, gold row, RESTORE
const ROW_SPREAD := [0.14, 0.34, 0.54, 0.74, 0.94]
## Board art nine-patch margins (its top tab + ripples and bottom ripples stay as drawn)
const BOARD_MARGINS := Vector4(70, 210, 70, 140)

var main: Node
var _box: Control
var _board: Control
var _inset: Control
var _last_tile: Control
## Parts that _layout() moves: [node, base y from the preview, share of the extra height]
var _placed: Array = []
var _back: Control
var _no_ads_card: Control
var _no_ads_btn: Control
var _no_ads_owned: Control
var _free_btn: Control
var _free_dots: Array = []
var _free_clock: Label
## product/bundle id -> its button
var _buttons := {}
## A bundle waiting for its confirming second tap, and the seconds it still waits
var _confirm_id := ""
var _confirm_until := 0.0
var _busy := false
var _armed := false
var _restore: Label
var _clock := 0.0


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.1, 0.07, 0.15, 0.7)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	# Every position below is first the one in shop_preview.png (1080x1920); _layout() then moves
	# the board up under the diamond + gold counter and, on taller phones, opens the gaps between
	# the rows and lets the board grow (see ROW_SPREAD)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._anchor(_box, Vector4(0.5, 0, 0.5, 0), Vector4(-540, 0, 540, 1920))
	add_child(_box)
	_board = _board_art()
	_box.add_child(_board)
	if _kit():
		# A teal band behind the cards (as the old board had), so cream cards don't merge into
		# the cream panel; _layout() stretches it from NO ADS to the gold row
		_inset = _panel(Rect2(0, 0, 10, 10), TEAL, 40)
		(_inset.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(0)
		_box.add_child(_inset)
	var title: Control
	if _kit():
		title = main.kit_plate("SHOP", 560.0, 150.0)
		title.position = Vector2(260, BOARD.position.y + KIT_TOP - 75.0)
	else:
		var tl: Label = main._label(112, CREAM)
		tl.text = "SHOP"
		tl.position = Vector2(0, TITLE_Y - 70)
		tl.size = Vector2(1080, 140)
		title = tl
	_box.add_child(title)
	_place(title, 0.0)

	# --- NO ADS (the card has the mark and the words; the owned look has the tick)
	_no_ads_card = _art("shop_card_no_ads", NO_ADS_CARD, BOX, 40)
	_box.add_child(_no_ads_card)
	_place(_no_ads_card, ROW_SPREAD[0])
	if _kit():
		_no_ads_face(_no_ads_card)
	elif Art.tex("shop_card_no_ads") == null:
		var nl: Label = main._label(76, PANEL_TEXT, false)
		nl.text = "NO ADS"
		nl.position = Vector2(240, 40)
		nl.size = Vector2(380, 150)
		_no_ads_card.add_child(nl)
	_no_ads_owned = _art("shop_card_no_ads_owned", NO_ADS_CARD, Color("#d9f2df"), 40)
	_box.add_child(_no_ads_owned)
	_place(_no_ads_owned, ROW_SPREAD[0])
	if _kit():
		_no_ads_face(_no_ads_owned)
		var tick: TextureRect = main._image(Art.tex("missions_check"))
		tick.position = Vector2(NO_ADS_BTN.position.x - NO_ADS_CARD.position.x + 90, 50)
		tick.size = Vector2(130, 130)
		_no_ads_owned.add_child(tick)
	_no_ads_btn = _price_button(Store.price_text(Shop.NO_ADS), NO_ADS_BTN.size, "shop_button_price", GREEN)
	_no_ads_btn.position = NO_ADS_BTN.position
	_box.add_child(_no_ads_btn)
	_place(_no_ads_btn, ROW_SPREAD[0])
	_buttons[Shop.NO_ADS["id"]] = _no_ads_btn

	# --- DIAMONDS: FREE card + 5 packs (3 x 2)
	var tiles := [{"free": true}]
	tiles.append_array(Shop.PACKS)
	for i in tiles.size():
		var r := Rect2(TILE_X0 + (i % 3) * TILE_STEP_X, ROW_Y[i / 3], TILE.x, TILE.y)
		var p: Dictionary = tiles[i]
		if p.has("free"):
			var ft := _art("shop_card_free", r, Color("#cdeedc"), 36)
			_box.add_child(ft)
			_place(ft, ROW_SPREAD[1])
			_build_free(ft)
			continue
		var tile := _art("shop_card_pack", r, BOX, 36)
		_box.add_child(tile)
		_place(tile, ROW_SPREAD[1 + i / 3])
		tile.add_child(_pile("shop_dia_%d" % i, PILE_Y, i, true))
		tile.add_child(_amount(int(p["dia"]), AMOUNT_Y))
		var b := _price_button(Store.price_text(p), TILE_BTN.size, "shop_button_price", GREEN)
		b.position = TILE_BTN.position
		tile.add_child(b)
		_buttons[p["id"]] = b

	# --- GOLD for diamonds
	for i in Shop.GOLD_BUNDLES.size():
		var g: Dictionary = Shop.GOLD_BUNDLES[i]
		var r := Rect2(TILE_X0 + i * TILE_STEP_X, ROW_Y[2], TILE.x, GOLD_TILE_H)
		var tile := _art("shop_card_gold", r, BOX, 36)
		_box.add_child(tile)
		_place(tile, ROW_SPREAD[3])
		_last_tile = tile
		tile.add_child(_pile("shop_gold_%d" % (i + 1), GOLD_PILE_Y, i, false))
		tile.add_child(_amount(int(g["gold"]), GOLD_AMOUNT_Y))
		var b := _dia_button(int(g["dia"]), GOLD_BTN.size)
		b.position = GOLD_BTN.position
		tile.add_child(b)
		_buttons[g["id"]] = b

	# --- RESTORE (iOS needs it; harmless on Android)
	_restore = main._label(40, PANEL_TEXT, false) if _kit() else main._label(40, GOLD_LIGHT)
	_restore.text = "RESTORE PURCHASES"
	_restore.position = Vector2(290, RESTORE_Y - 35)
	_restore.size = Vector2(500, 70)
	_box.add_child(_restore)
	_place(_restore, ROW_SPREAD[4])
	get_viewport().size_changed.connect(_layout)
	_layout()

	var has_back := Art.tex("ui_button_back") != null
	_back = main._button("ui_button_back" if has_back else "ui_button_next", "<", 120)
	if _back is TextureRect and not has_back:
		(_back as TextureRect).flip_h = true
	var pad: float = main.top_pad()
	main._anchor(_back, Vector4(0, 0, 0, 0), Vector4(30, 40 + pad, 150, 160 + pad))
	add_child(_back)


func _place(node: Control, share: float) -> void:
	_placed.append([node, node.position.y, share])


func _board_art() -> Control:
	if _kit():
		var kp: Control = main.kit_panel()
		kp.position = BOARD.position + Vector2(0, KIT_TOP)
		kp.scale = Vector2(KIT_PANEL_SCALE, KIT_PANEL_SCALE)
		kp.size = (BOARD.size + Vector2(0, KIT_BOTTOM - KIT_TOP)) / KIT_PANEL_SCALE
		return kp
	var tex := Art.tex("shop_board")
	if tex == null:
		return _panel(BOARD, Color("#3e9a93"), 60)
	var n := NinePatchRect.new()
	n.texture = tex
	n.patch_margin_left = int(BOARD_MARGINS.x)
	n.patch_margin_top = int(BOARD_MARGINS.y)
	n.patch_margin_right = int(BOARD_MARGINS.z)
	n.patch_margin_bottom = int(BOARD_MARGINS.w)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.position = BOARD.position
	n.size = BOARD.size
	return n


## Board right under the counter row; on taller screens the board grows (up to MAX_EXTRA) and the
## rows spread out inside it. On short screens it keeps the preview's size and stays on screen.
func _layout() -> void:
	if _board == null:
		return
	var h := get_viewport_rect().size.y
	var top: float = 56.0 + main.top_pad() + BOARD_UNDER_COUNTER - (KIT_TOP - 75.0 if _kit() else 0.0)
	var extra := h - BOTTOM_MARGIN - top - BOARD.size.y
	if extra < 0.0:
		top = maxf(h - BOTTOM_MARGIN - BOARD.size.y, 150.0)
		extra = 0.0
	if extra > MAX_EXTRA:
		top += (extra - MAX_EXTRA) * LEFTOVER_ABOVE
		extra = MAX_EXTRA
	var dy := top - BOARD.position.y
	_board.position.y = top + (KIT_TOP if _kit() else 0.0)
	if _kit():
		_board.size.y = (BOARD.size.y + extra + KIT_BOTTOM - KIT_TOP) / KIT_PANEL_SCALE
	else:
		_board.size.y = BOARD.size.y + extra
	for p in _placed:
		(p[0] as Control).position.y = float(p[1]) + dy + float(p[2]) * extra
	if _inset and _last_tile:
		# Inside the panel's cream area, the same 22 px around the cards on every side
		var t0 := _no_ads_card.position.y - INSET_PAD
		_inset.position = Vector2(NO_ADS_CARD.position.x - INSET_PAD, t0)
		_inset.size = Vector2(NO_ADS_CARD.size.x + 2.0 * INSET_PAD, _last_tile.position.y + GOLD_TILE_H + INSET_PAD - t0)


## The FREE card: its art has the diamond; "+1", today's 3 dots and the ad button go on top
## NO ADS on a kit card: the ad TV with a coral slash and the words, in the game font
func _no_ads_face(card: Control) -> void:
	var tv: TextureRect = main._image(Art.tex("icon_ad"))
	tv.position = Vector2(50, 40)
	tv.size = Vector2(150, 150)
	card.add_child(tv)
	var slash := Control.new()
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slash.position = tv.position
	slash.size = tv.size
	slash.draw.connect(func() -> void:
		slash.draw_line(Vector2(28, 28), Vector2(122, 122), INK, 22.0, true)
		slash.draw_line(Vector2(28, 28), Vector2(122, 122), Color("#e76f51"), 12.0, true))
	card.add_child(slash)
	var nl: Label = main._label(84, PANEL_TEXT, false)
	nl.text = "NO ADS"
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if Loc.lang != "en":
		# A longer wording takes two lines on the card rather than shrinking to a small one
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.set("max_lines", 2)
		nl.set("fit_height", 150.0)
	nl.position = Vector2(225, 40)
	nl.size = Vector2(380, 150)
	if Loc.lang != "en":
		# The price button sits over the card's right end: a longer word must stop before it
		nl.size.x = NO_ADS_BTN.position.x - NO_ADS_CARD.position.x - nl.position.x - 14.0
	card.add_child(nl)


func _build_free(tile: Control) -> void:
	if _kit() or Art.tex("shop_card_free") == null:
		var d: Control = main._diamond_icon(120)
		d.position = Vector2(40, 34)
		tile.add_child(d)
	var plus: Label = main._label(64, PANEL_TEXT, false)
	plus.text = Num.plus(Shop.AD_DIA)
	plus.position = FREE_PLUS - Vector2(60, 45)
	plus.size = Vector2(120, 90)
	tile.add_child(plus)
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 18)
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.position = FREE_DOTS - Vector2(80, 16)
	dots.size = Vector2(160, 32)
	tile.add_child(dots)
	for k in Shop.AD_PER_DAY:
		var dot := Control.new()
		dot.custom_minimum_size = Vector2(30, 30)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.set_meta("on", true)
		dot.draw.connect(func() -> void:
			var on := bool(dot.get_meta("on"))
			dot.draw_circle(Vector2(15, 15), 13, Color("#8fe3ff") if on else Color(INK, 0.15))
			dot.draw_arc(Vector2(15, 15), 13, 0, TAU, 24, INK, 3.5, true))
		dots.add_child(dot)
		_free_dots.append(dot)
	_free_btn = _ad_button(TILE_BTN.size)
	_free_btn.position = TILE_BTN.position
	tile.add_child(_free_btn)
	# Out of ads today: the button's place shows the time until tomorrow's
	_free_clock = main._label(46, PANEL_TEXT, false)
	_free_clock.position = TILE_BTN.position
	_free_clock.size = TILE_BTN.size
	tile.add_child(_free_clock)


func open() -> void:
	_layout()
	_armed = false
	_busy = false
	_confirm_id = ""
	refresh()


func refresh() -> void:
	var shop = main.shop
	_no_ads_btn.visible = not shop.no_ads
	_no_ads_card.visible = not shop.no_ads
	_no_ads_owned.visible = shop.no_ads
	var left: int = shop.ads_left(main._today())
	for k in _free_dots.size():
		_free_dots[k].set_meta("on", k < left)
		_free_dots[k].queue_redraw()
	_free_btn.visible = left > 0
	_free_clock.visible = left <= 0
	_free_btn.modulate = Color.WHITE if Ads.rewarded_ready("shop_diamond") else Color(1, 1, 1, 0.45)
	_update_clock()
	# Store prices (the player's own currency once the store answered) and what can be bought
	var sell := [Shop.NO_ADS]
	sell.append_array(Shop.PACKS)
	for p in sell:
		var b: Control = _buttons[p["id"]]
		var l: Label = b.get_meta("label", null)
		if l and l.text != Store.price_text(p):
			l.text = Store.price_text(p)
			_fit(l, float(b.get_meta("fit_w", 200.0)))
		if not _busy:
			b.modulate = Color.WHITE if Store.can_buy(String(p["id"])) else Color(1, 1, 1, 0.45)
	for g in Shop.GOLD_BUNDLES:
		var b: Control = _buttons[g["id"]]
		var l: Label = b.get_meta("label")
		var confirming := _confirm_id == String(g["id"])
		l.text = "BUY?" if confirming else _num(int(g["dia"]))
		(b.get_meta("icon") as Control).visible = not confirming
		b.modulate = Color(1, 1, 1, 1) if main.dia.can_spend(int(g["dia"])) else Color(1, 1, 1, 0.55)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _confirm_id != "":
		_confirm_until -= delta
		if _confirm_until <= 0.0:
			_confirm_id = ""
			refresh()
	_clock -= delta
	if _clock <= 0.0:
		_update_clock()


## Out of free diamonds: the button's place shows the time until tomorrow's ("5h 12m")
func _update_clock() -> void:
	_clock = 20.0
	var left := int(ceil(main._seconds_to_next_day()))
	_free_clock.text = Loc.f("{h}h {m}m", {"h": left / 3600, "m": "%02d" % ((left % 3600) / 60)})


# ================================================================= actions

## The diamonds themselves are given (and saved) by main._store_grant when the store confirms;
## here only the flight to the counter
func _buy_pack(p: Dictionary, b: Control) -> void:
	if not Store.can_buy(String(p["id"])):
		_shake(b)
		return
	_busy = true
	b.modulate = Color(1, 1, 1, 0.6)
	Store.buy(get_tree(), String(p["id"]), func(ok: bool) -> void:
		_busy = false
		b.modulate = Color.WHITE
		if ok:
			main._fly_diamonds(int(p["dia"]), b.get_global_rect().get_center())
		refresh())


func _buy_no_ads() -> void:
	if not Store.can_buy(String(Shop.NO_ADS["id"])):
		_shake(_no_ads_btn)
		return
	_busy = true
	_no_ads_btn.modulate = Color(1, 1, 1, 0.6)
	Store.buy(get_tree(), String(Shop.NO_ADS["id"]), func(ok: bool) -> void:
		_busy = false
		_no_ads_btn.modulate = Color.WHITE
		if not ok or not main.shop.no_ads:
			refresh()
			return
		main._play("purchase", 1.0, -4.0)
		refresh()
		main._pop(_no_ads_owned, 1.06))


func _watch_ad() -> void:
	if not Ads.rewarded_ready("shop_diamond"):
		_shake(_free_btn)
		return
	_busy = true
	Ads.show_rewarded(get_tree(), "shop_diamond", func(ok: bool) -> void:
		_busy = false
		if not ok:
			return
		main.shop.use_ad(main._today())
		main.dia.add(Shop.AD_DIA)
		main._save()
		main._fly_diamonds(Shop.AD_DIA, _free_btn.get_global_rect().get_center())
		refresh())


## First tap asks (BUY?), the second within 2.5 s buys: diamonds are scarce, no accidental spend
func _tap_bundle(g: Dictionary, b: Control) -> void:
	var id := String(g["id"])
	if not main.dia.can_spend(int(g["dia"])):
		_shake(b)
		return
	if _confirm_id != id:
		_confirm_id = id
		_confirm_until = 2.5
		main._play("click")
		refresh()
		return
	_confirm_id = ""
	main.dia.spend(int(g["dia"]))
	main.gold += int(g["gold"])
	main._save()
	main._count_dia()
	main._fly_coins(int(g["gold"]) / 20, 0.6, b.get_global_rect().get_center())
	get_tree().create_timer(0.6).timeout.connect(func() -> void: main._count_gold(0.8))
	refresh()


func _do_restore() -> void:
	_busy = true
	Store.restore(get_tree(), func(ids: Array) -> void:
		_busy = false
		# Owned purchases were already delivered through main._store_grant; this only makes sure
		if ids.has(Shop.NO_ADS["id"]) and not main.shop.no_ads:
			main.shop.no_ads = true
			main._save()
		refresh())


# ================================================================= input

func _hit(c: Control, pos: Vector2) -> bool:
	return c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.index != 0:
		return
	# Taps act on release, and only for a finger that went down while this screen was up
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
	if _busy:
		return
	if _hit(_no_ads_btn, pos):
		main._press(_no_ads_btn)
		_buy_no_ads()
		return
	if _hit(_free_btn, pos):
		main._press(_free_btn)
		_watch_ad()
		return
	for p in Shop.PACKS:
		var b: Control = _buttons[p["id"]]
		if _hit(b, pos):
			main._press(b)
			_buy_pack(p, b)
			return
	for g in Shop.GOLD_BUNDLES:
		var b: Control = _buttons[g["id"]]
		if _hit(b, pos):
			main._press(b)
			_tap_bundle(g, b)
			return
	if _hit(_restore, pos):
		main._play("click")
		_do_restore()
		return
	# A tap anywhere else drops a waiting BUY?
	if _confirm_id != "":
		_confirm_id = ""
		refresh()


# ================================================================= placeholder pieces

func _panel(r: Rect2, fill: Color, radius: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(6)
	sb.border_color = INK
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## UI kit (pack 44): the shop's cards and buttons come from the shared kit, words in the game font
const KIT_CARDS := {"shop_card_pack": "", "shop_card_gold": "", "shop_card_free": "selected",
	"shop_card_no_ads": "", "shop_card_no_ads_owned": "done"}
const KIT_BUTTONS := {"shop_button_price": "primary", "shop_button_dia": "secondary", "shop_button_ad": "primary"}


## With the kit the board starts lower (the plate sits across its top edge, no title band inside)
## and reaches a little lower (RESTORE stays above the waterline)
const KIT_TOP := 105.0
const KIT_PANEL_SCALE := 0.7
const INSET_PAD := 22.0
const KIT_BOTTOM := 60.0


static func _kit() -> bool:
	return Art.has("kit_panel")


## A part of the screen from pack 38 art, stretched to its spot; a plain box until the art is there
func _art(id: String, r: Rect2, fallback: Color, radius: int) -> Control:
	if _kit() and KIT_CARDS.has(id):
		var k: Control = main.kit_card(String(KIT_CARDS[id]))
		k.position = r.position
		k.size = r.size
		k.pivot_offset = r.size / 2.0
		return k
	var tex := Art.tex(id)
	var c: Control
	if tex:
		var t: TextureRect = main._image(tex)
		t.stretch_mode = TextureRect.STRETCH_SCALE
		c = t
	else:
		c = _panel(Rect2(Vector2.ZERO, r.size), fallback, radius)
	c.position = r.position
	c.size = r.size
	c.pivot_offset = r.size / 2.0
	return c


## A button body: the art (empty face) or a plain pill
func _button_body(art_id: String, sz: Vector2, color: Color) -> Control:
	if _kit() and KIT_BUTTONS.has(art_id):
		return main.kit_button(String(KIT_BUTTONS[art_id]), "", sz.x, sz.y)
	if Art.tex(art_id):
		return _art(art_id, Rect2(Vector2.ZERO, sz), color, 30)
	var p := _panel(Rect2(Vector2.ZERO, sz), color, int(sz.y * 0.4))
	(p.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 12
	p.pivot_offset = sz / 2.0
	return p


## The art's face sits above its bottom lip: text centres a little high
func _face_label(size: int, sz: Vector2) -> Label:
	var l: Label = main._label(size, Color.WHITE)
	l.position = Vector2(0, -sz.y * 0.06)
	l.size = sz
	return l


func _price_button(text: String, sz: Vector2, art_id: String, color: Color) -> Control:
	var b := _button_body(art_id, sz, color)
	var l := _face_label(int(sz.y * (0.54 if _kit() else 0.48)), sz)
	l.text = text
	b.add_child(l)
	_fit(l, sz.x - 40.0)
	b.set_meta("label", l)
	b.set_meta("fit_w", sz.x - 40.0)
	return b


## Diamond icon + the number of diamonds a gold bundle costs, on the teal button
func _dia_button(n: int, sz: Vector2) -> Control:
	var b := _button_body("shop_button_dia", sz, TEAL)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = Vector2(0, -sz.y * 0.06)
	row.size = sz
	b.add_child(row)
	var d: Control = main._diamond_icon(sz.y * 0.6)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(d)
	var l: Label = main._label(int(sz.y * (0.54 if _kit() else 0.48)), Color.WHITE)
	l.text = _num(n)
	row.add_child(l)
	b.set_meta("label", l)
	b.set_meta("icon", d)
	return b


## The FREE card's button: the art has the TV and FREE drawn in
func _ad_button(sz: Vector2) -> Control:
	if _kit():
		var kb := _button_body("shop_button_ad", sz, Color("#57cc99"))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position = Vector2(0, -sz.y * 0.06)
		row.size = sz
		kb.add_child(row)
		var fl: Label = main._label(int(sz.y * 0.56), Color.WHITE)
		fl.text = "FREE"
		# A word much longer than FREE gets a smaller TV beside it, then gets smaller itself rather
		# than run off the button
		var tv_k := 0.72
		var word_w := fl.get_theme_font("font").get_string_size(fl.atr(fl.text), HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz.y * 0.56)).x
		var pad := 28.0
		if Loc.lang != "en" and word_w > sz.x - sz.y * tv_k - 36.0:
			tv_k = 0.46
			pad = 30.0
			row.add_theme_constant_override("separation", 4)
		var tv: TextureRect = main._image(Art.tex("icon_ad"))
		tv.custom_minimum_size = Vector2(sz.y * tv_k, sz.y * tv_k)
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tv)
		fl.set("max_w", sz.x - sz.y * tv_k - float(row.get_theme_constant("separation")) - pad)
		row.add_child(fl)
		return kb
	if Art.tex("shop_button_ad"):
		return _button_body("shop_button_ad", sz, Color("#7cc142"))
	var b := _button_body("", sz, Color("#7cc142"))
	var l := _face_label(int(sz.y * 0.44), sz)
	l.text = "FREE"
	b.add_child(l)
	return b


## A pack's pile (shop_dia_1..5 / shop_gold_1..3), centred on the card at height cy
func _pile(id: String, cy: float, tier: int, dia: bool) -> Control:
	var r := Rect2(Vector2((TILE.x - PILE.x) / 2.0, cy - PILE.y / 2.0), PILE)
	var tex := Art.tex(id)
	if tex:
		var t: TextureRect = main._image(tex)
		t.position = r.position
		t.size = r.size
		return t
	return _dia_pile(tier, r) if dia else _coin_pile(tier, r)


## The pack's amount, dark on the cream card
func _amount(n: int, cy: float) -> Label:
	var l: Label = main._label(60, AMOUNT_COLOR, false)
	l.text = _num(n)
	l.position = Vector2(0, cy - 40.0)
	l.size = Vector2(TILE.x, 80)
	return l


func _fit(l: Label, w: float) -> void:
	var fs := l.get_theme_font_size("font_size")
	while fs > 20 and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 2
	l.add_theme_font_size_override("font_size", fs)


## Placeholder pile: more diamonds for bigger packs (the real art draws one pile per pack)
func _dia_pile(tier: int, r: Rect2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = r.position
	c.size = r.size
	var spots := [[Vector2(0.5, 0.5)], [Vector2(0.36, 0.55), Vector2(0.64, 0.5)],
		[Vector2(0.28, 0.6), Vector2(0.72, 0.6), Vector2(0.5, 0.42)],
		[Vector2(0.22, 0.64), Vector2(0.5, 0.66), Vector2(0.78, 0.64), Vector2(0.38, 0.38), Vector2(0.62, 0.38)],
		[Vector2(0.18, 0.68), Vector2(0.4, 0.7), Vector2(0.62, 0.7), Vector2(0.84, 0.68), Vector2(0.3, 0.42), Vector2(0.54, 0.4), Vector2(0.74, 0.44), Vector2(0.5, 0.18)]]
	var list: Array = spots[clampi(tier - 1, 0, spots.size() - 1)]
	var s := 96.0 if list.size() <= 3 else 78.0
	for p in list:
		var d: Control = main._diamond_icon(s)
		var v: Vector2 = p
		d.position = Vector2(v.x * r.size.x, v.y * r.size.y) - Vector2(s, s) / 2.0
		c.add_child(d)
	return c


func _coin_pile(tier: int, r: Rect2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = r.position
	c.size = r.size
	var n: int = [1, 3, 6][clampi(tier, 0, 2)]
	var s := 96.0 if n <= 3 else 74.0
	for k in n:
		var col := k % 3
		var row := k / 3
		var cols := mini(n, 3)
		var x := r.size.x / 2.0 + (col - (cols - 1) / 2.0) * s * 0.72
		var y := r.size.y * 0.62 - row * s * 0.42
		var coin: Control = main._coin_icon(s)
		coin.position = Vector2(x, y) - Vector2(s, s) / 2.0
		c.add_child(coin)
	return c


func _shake(c: Control) -> void:
	main._play("error", 1.0, -4.0)
	var x := c.position.x
	var tw := create_tween()
	for k in [14.0, -12.0, 8.0, -4.0, 0.0]:
		tw.tween_property(c, "position:x", x + k, 0.05)


static func _num(n: int) -> String:
	return Num.fmt(n)
