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
## Purchases go through store.gd and the ad through ads.gd: both STUBS that succeed at once.

signal closed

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
const X0 := 60.0
const TILE_W := 300.0
const TILE_GAP := 30.0
const HEADER_DROP := 110.0

var main: Node
var _box: Control
var _back: Control
var _no_ads_card: Control
var _no_ads_btn: Control
var _no_ads_tick: Control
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
	shade.color = Color(0.12, 0.09, 0.18, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Everything sits HEADER_DROP lower than the 1080x1700 box's top so the SHOP title stays clear of
	# the diamond + gold counter row on 16:9 phones (as on the album)
	main._anchor(_box, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-540, -850 + HEADER_DROP, 540, 850 + HEADER_DROP))
	add_child(_box)
	var title: Label = main._label(84, Color.WHITE)
	title.text = "SHOP"
	main._anchor(title, Vector4(0, 0, 1, 0), Vector4(0, 50, 0, 160))
	_box.add_child(title)

	# --- NO ADS
	_no_ads_card = _panel(Rect2(X0, 200, 960, 230), BOX, 40)
	_box.add_child(_no_ads_card)
	var no_ads_icon := _no_ads_icon(170)
	no_ads_icon.position = Vector2(40, 30)
	_no_ads_card.add_child(no_ads_icon)
	var nl: Label = main._label(76, PANEL_TEXT, false)
	nl.text = "NO ADS"
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	nl.position = Vector2(240, 40)
	nl.size = Vector2(380, 150)
	_no_ads_card.add_child(nl)
	_no_ads_btn = _price_button(Store.price_text(Shop.NO_ADS), Vector2(280, 130), GREEN)
	_no_ads_btn.position = Vector2(640, 50)
	_no_ads_card.add_child(_no_ads_btn)
	_buttons[Shop.NO_ADS["id"]] = _no_ads_btn
	_no_ads_tick = _tick(120)
	_no_ads_tick.position = Vector2(720, 55)
	_no_ads_card.add_child(_no_ads_tick)

	# --- DIAMONDS: FREE tile + 5 packs
	var tiles := [{"free": true}]
	tiles.append_array(Shop.PACKS)
	for i in tiles.size():
		var col := i % 3
		var row := i / 3
		var r := Rect2(X0 + col * (TILE_W + TILE_GAP), 470 + row * 350, TILE_W, 320)
		var tile := _panel(r, BOX, 36)
		_box.add_child(tile)
		var p: Dictionary = tiles[i]
		if p.has("free"):
			_build_free(tile)
			continue
		tile.add_child(_dia_pile(i, Rect2(30, 14, 240, 130)))
		var amt: Label = main._label(56, PANEL_TEXT, false)
		amt.text = _num(int(p["dia"]))
		amt.position = Vector2(0, 160)
		amt.size = Vector2(TILE_W, 64)
		tile.add_child(amt)
		var b := _price_button(Store.price_text(p), Vector2(250, 96), GREEN)
		b.position = Vector2(25, 214)
		tile.add_child(b)
		_buttons[p["id"]] = b

	# --- GOLD for diamonds
	for i in Shop.GOLD_BUNDLES.size():
		var g: Dictionary = Shop.GOLD_BUNDLES[i]
		var r := Rect2(X0 + i * (TILE_W + TILE_GAP), 1180, TILE_W, 300)
		var tile := _panel(r, BOX, 36)
		_box.add_child(tile)
		tile.add_child(_coin_pile(i, Rect2(30, 10, 240, 120)))
		var amt: Label = main._label(56, PANEL_TEXT, false)
		amt.text = _num(int(g["gold"]))
		amt.position = Vector2(0, 140)
		amt.size = Vector2(TILE_W, 64)
		tile.add_child(amt)
		var b := _dia_button(int(g["dia"]), Vector2(250, 96))
		b.position = Vector2(25, 194)
		tile.add_child(b)
		_buttons[g["id"]] = b

	# --- RESTORE (iOS needs it; harmless on Android)
	_restore = main._label(36, Color(1, 1, 1, 0.8))
	_restore.text = "RESTORE PURCHASES"
	main._anchor(_restore, Vector4(0.5, 0, 0.5, 0), Vector4(-260, 1510, 260, 1570))
	_box.add_child(_restore)

	var has_back := Art.tex("ui_button_back") != null
	_back = main._button("ui_button_back" if has_back else "ui_button_next", "<", 120)
	if _back is TextureRect and not has_back:
		(_back as TextureRect).flip_h = true
	var pad: float = main.top_pad()
	main._anchor(_back, Vector4(0, 0, 0, 0), Vector4(30, 40 + pad, 150, 160 + pad))
	add_child(_back)


func _build_free(tile: Control) -> void:
	var d: Control = main._diamond_icon(120)
	d.position = Vector2(60, 34)
	tile.add_child(d)
	var plus: Label = main._label(60, PANEL_TEXT, false)
	plus.text = "+%d" % Shop.AD_DIA
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	plus.position = Vector2(180, 54)
	plus.size = Vector2(110, 80)
	tile.add_child(plus)
	# What is left today: one dot per ad (the countdown-dot style the player knows from FLY)
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 14)
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.position = Vector2(0, 168)
	dots.size = Vector2(TILE_W, 34)
	tile.add_child(dots)
	for k in Shop.AD_PER_DAY:
		var dot := Control.new()
		dot.custom_minimum_size = Vector2(26, 26)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.set_meta("on", true)
		dot.draw.connect(func() -> void:
			var on := bool(dot.get_meta("on"))
			dot.draw_circle(Vector2(13, 13), 12, Color("#8fe3ff") if on else Color(INK, 0.2))
			dot.draw_arc(Vector2(13, 13), 12, 0, TAU, 24, INK, 3, true))
		dots.add_child(dot)
		_free_dots.append(dot)
	_free_btn = _ad_button(Vector2(250, 96))
	_free_btn.position = Vector2(25, 214)
	tile.add_child(_free_btn)
	_free_clock = main._label(40, PANEL_TEXT, false)
	_free_clock.position = Vector2(25, 214)
	_free_clock.size = Vector2(250, 96)
	tile.add_child(_free_clock)


func open() -> void:
	_armed = false
	_busy = false
	_confirm_id = ""
	refresh()


func refresh() -> void:
	var shop = main.shop
	_no_ads_btn.visible = not shop.no_ads
	_no_ads_tick.visible = shop.no_ads
	var left: int = shop.ads_left(main._today())
	for k in _free_dots.size():
		_free_dots[k].set_meta("on", k < left)
		_free_dots[k].queue_redraw()
	_free_btn.visible = left > 0
	_free_clock.visible = left <= 0
	_update_clock()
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
	var t := Time.get_time_dict_from_system()
	var left := 86400 - (int(t["hour"]) * 3600 + int(t["minute"]) * 60 + int(t["second"]))
	_free_clock.text = "%dh %02dm" % [left / 3600, (left % 3600) / 60]


# ================================================================= actions

func _buy_pack(p: Dictionary, b: Control) -> void:
	_busy = true
	b.modulate = Color(1, 1, 1, 0.6)
	Store.buy(get_tree(), String(p["id"]), func(ok: bool) -> void:
		_busy = false
		b.modulate = Color.WHITE
		if not ok:
			return
		main.dia.add(int(p["dia"]))
		main._save()
		main._fly_diamonds(int(p["dia"]), b.get_global_rect().get_center())
		refresh())


func _buy_no_ads() -> void:
	_busy = true
	_no_ads_btn.modulate = Color(1, 1, 1, 0.6)
	Store.buy(get_tree(), String(Shop.NO_ADS["id"]), func(ok: bool) -> void:
		_busy = false
		_no_ads_btn.modulate = Color.WHITE
		if not ok:
			return
		main.shop.no_ads = true
		main._save()
		main._play("perfect", 1.2, -4.0)
		refresh()
		main._pop(_no_ads_tick, 1.5))


func _watch_ad() -> void:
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
		if ids.has(Shop.NO_ADS["id"]):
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


func _pill(sz: Vector2, color: Color) -> Control:
	var p := _panel(Rect2(Vector2.ZERO, sz), color, int(sz.y * 0.4))
	(p.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 12
	p.pivot_offset = sz / 2.0
	return p


func _price_button(text: String, sz: Vector2, color: Color) -> Control:
	var b := _pill(sz, color)
	var l: Label = main._label(int(sz.y * 0.4), Color.WHITE)
	l.text = text
	l.position = Vector2(0, -4)
	l.size = sz
	b.add_child(l)
	return b


## Diamond icon + the number of diamonds a gold bundle costs
func _dia_button(n: int, sz: Vector2) -> Control:
	var b := _pill(sz, TEAL)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = Vector2(0, -4)
	row.size = sz
	b.add_child(row)
	var d: Control = main._diamond_icon(sz.y * 0.62)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(d)
	var l: Label = main._label(int(sz.y * 0.42), Color.WHITE)
	l.text = _num(n)
	row.add_child(l)
	b.set_meta("label", l)
	b.set_meta("icon", d)
	return b


## The free tile's button: the ad TV icon + FREE (same language as CONTINUE?'s ad button)
func _ad_button(sz: Vector2) -> Control:
	var b := _pill(sz, Color("#7cc142"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = Vector2(0, -4)
	row.size = sz
	b.add_child(row)
	var tv_tex := Art.tex("ui_icon_ad")
	if tv_tex:
		var tv: TextureRect = main._image(tv_tex)
		tv.custom_minimum_size = Vector2(sz.y * 0.66, sz.y * 0.66)
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tv)
	var l: Label = main._label(int(sz.y * 0.42), Color.WHITE)
	l.text = "FREE"
	row.add_child(l)
	return b


## Placeholder NO ADS mark: the ad TV icon crossed out
func _no_ads_icon(s: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(s, s)
	var tv_tex := Art.tex("ui_icon_ad")
	if tv_tex:
		var tv: TextureRect = main._image(tv_tex)
		tv.size = Vector2(s, s)
		c.add_child(tv)
	var cross := Control.new()
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.size = Vector2(s, s)
	cross.draw.connect(func() -> void:
		cross.draw_line(Vector2(s * 0.12, s * 0.12), Vector2(s * 0.88, s * 0.88), INK, 22, true)
		cross.draw_line(Vector2(s * 0.12, s * 0.12), Vector2(s * 0.88, s * 0.88), Color("#e76f51"), 12, true))
	c.add_child(cross)
	return c


func _tick(s: float) -> Control:
	var tex := Art.tex("missions_check")
	var c: Control
	if tex:
		c = main._image(tex)
	else:
		c = Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void:
			c.draw_polyline(PackedVector2Array([Vector2(s * 0.15, s * 0.5), Vector2(s * 0.4, s * 0.75), Vector2(s * 0.85, s * 0.22)]), GREEN, 18, true))
	c.size = Vector2(s, s)
	c.pivot_offset = c.size / 2.0
	return c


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
	var x := c.position.x
	var tw := create_tween()
	for k in [14.0, -12.0, 8.0, -4.0, 0.0]:
		tw.tween_property(c, "position:x", x + k, 0.05)


static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
