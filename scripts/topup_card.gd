extends Control
## Top-up window: UNLOCK pressed on a stone or map without enough gold. Shows the missing gold
## and one button that covers it with diamonds (Shop.topup_cost); with too few diamonds the
## button becomes SHOP instead. Close X. Items keep their single gold price everywhere else.
## Art: pack 39 v2 (topup_panel with the baked title and coin, topup_button_topup with TOP UP
## baked, topup_button_shop) and ui_button_close; plain boxes stand in for any that are missing.

signal closed

const Num := preload("res://scripts/num.gd")
const Shop := preload("res://scripts/shop.gd")
const Art := preload("res://scripts/art.gd")
const ShopScreen := preload("res://scripts/shop_screen.gd")
const INK := Color("#2b2235")
## Pack 39 v2 layout, measured on topup_preview_pay/_shop.png: the panel art at its own size,
## NUM = the slot's free part right of the baked coin, PAY_NUM = the free right part of TOP UP
## UI kit layout (pack 44, 2026-12-15): kit panel with the NOT ENOUGH GOLD plate, the missing gold
## on a kit card, TOP UP (teal) with the diamond price, or SHOP (green); every word in the game font.
const PANEL := Vector2(900, 740)
const SLOT := Rect2(130, 140, 640, 200)
const NUM := Rect2(130, 140, 640, 200)
const BTN := Rect2(150, 380, 600, 190)
const PAY_NUM := Rect2(0, 0, 600, 176)
const CLOSE := Rect2(786, -64, 140, 140)
const NUM_FONT := 110

var main: Node
var card: Control
var missing_l: Label
var btn_pay: Control
var pay_l: Label
var pay_icon: Control
var btn_shop: Control
var btn_close: Control
var _armed := false
var _missing := 0
var _cost := 0
var _on_paid: Callable


func build() -> void:
	main._anchor(self, Vector4(0, 0, 1, 1), Vector4.ZERO)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# Layout from the design tool's topup_preview_pay/_shop.png (pack 39); plain boxes without the art
	var w := PANEL.x
	var h := PANEL.y
	card = main.kit_panel()
	main._anchor(card, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-w / 2.0, -h / 2.0 + 26.0, w / 2.0, h / 2.0 + 26.0))
	card.pivot_offset = PANEL / 2.0
	add_child(card)
	# The long title gets a wider plate (and the panel 80 px more room) so its words are not
	# shrunk far below the other windows' titles (user, 2026-12-16)
	main.kit_title(card, "NOT ENOUGH GOLD", w, 720.0)
	# The missing gold: the coin + the number, centred on a cream card
	var slot: Control = main.kit_card()
	slot.position = SLOT.position
	slot.size = SLOT.size
	card.add_child(slot)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = NUM.position + Vector2(0, -6)
	row.size = NUM.size
	card.add_child(row)
	var coin: Control = main._coin_icon(116)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	missing_l = main._label(NUM_FONT, INK, false)
	row.add_child(missing_l)
	# Pay with diamonds (teal TOP UP + diamond + price) or, short of diamonds, the green SHOP
	btn_pay = main.kit_button("secondary", "", BTN.size.x, BTN.size.y)
	btn_pay.position = BTN.position
	card.add_child(btn_pay)
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 18)
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prow.position = PAY_NUM.position
	prow.size = PAY_NUM.size
	btn_pay.add_child(prow)
	var word: Label = main._label(76, Color.WHITE)
	word.text = "TOP UP"
	# A longer word may use most of the button's side margins, not all of them
	word.set("english", "TOP UP")
	word.set("slack", 1.3)
	prow.add_child(word)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(12, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prow.add_child(gap)
	pay_icon = main._diamond_icon(84)
	pay_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prow.add_child(pay_icon)
	pay_l = main._label(76, Color.WHITE)
	prow.add_child(pay_l)
	btn_shop = main.kit_button("primary", "SHOP", BTN.size.x, BTN.size.y, 80)
	btn_shop.position = BTN.position
	card.add_child(btn_shop)
	btn_close = main._image(Art.tex("ui_button_close"))
	btn_close.position = CLOSE.position
	btn_close.size = CLOSE.size
	btn_close.pivot_offset = CLOSE.size / 2.0
	card.add_child(btn_close)
	visible = false


## Opens for `missing` gold; on_paid runs after the diamonds were turned into exactly that gold
func open(missing: int, on_paid: Callable, over: Control = null) -> void:
	_place(over)
	_missing = missing
	_cost = Shop.topup_cost(missing)
	_on_paid = on_paid
	missing_l.text = Num.plus(missing)
	_fit_number()
	pay_l.text = Num.fmt(_cost)
	var can: bool = main.dia.can_spend(_cost)
	btn_pay.visible = can
	btn_shop.visible = not can
	_armed = false
	visible = true
	modulate.a = 0.0
	card.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shrinks the missing-gold number so long amounts (+10,000) stay clear of the baked coin
func _fit_number() -> void:
	var font := missing_l.get_theme_font("font")
	var size := NUM_FONT
	while size > 64 and font.get_string_size(missing_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > NUM.size.x - 190:
		size -= 4
	missing_l.add_theme_font_size_override("font_size", size)


## Centres the window on `over` (the menu's stone card) so the card behind is fully covered
func _place(over: Control) -> void:
	var dy := 26.0
	if over and over.is_visible_in_tree():
		# Cover the card and the UNLOCK button under it, so nothing peeks out below the window
		var r := over.get_global_rect()
		var buy: Control = main.get("btn_buy")
		if buy and buy.is_visible_in_tree() and buy.get_global_rect().position.y > r.position.y:
			r = r.merge(buy.get_global_rect())
		dy = r.get_center().y - get_global_rect().get_center().y
	card.offset_top = -PANEL.y / 2.0 + dy
	card.offset_bottom = PANEL.y / 2.0 + dy


func close() -> void:
	if not visible:
		return
	_armed = false
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func() -> void:
		visible = false
		closed.emit())


func _hit(c: Control, pos: Vector2) -> bool:
	return c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or modulate.a < 0.5:
		return
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.index != 0:
		return
	get_viewport().set_input_as_handled()
	if t.pressed:
		_armed = true
		return
	if not _armed:
		return
	_armed = false
	var pos := t.position
	if _hit(btn_close, pos):
		main._press(btn_close)
		close()
	elif _hit(btn_pay, pos):
		if not main.dia.spend(_cost):
			return
		main._press(btn_pay)
		main.gold += _missing
		main._count_dia()
		visible = false
		_on_paid.call()
	elif _hit(btn_shop, pos):
		main._press(btn_shop)
		visible = false
		main._open_shop()


func _box(sz: Vector2, fill: Color, radius: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(7)
	sb.border_color = INK
	p.add_theme_stylebox_override("panel", sb)
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _pill(sz: Vector2, color: Color) -> Control:
	var p := _box(sz, color, int(sz.y * 0.4))
	(p.get_theme_stylebox("panel") as StyleBoxFlat).border_width_bottom = 14
	p.pivot_offset = sz / 2.0
	return p
