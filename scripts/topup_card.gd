extends Control
## Top-up window: UNLOCK pressed on a stone or map without enough gold. Shows the missing gold
## and one button that covers it with diamonds (Shop.topup_cost); with too few diamonds the
## button becomes SHOP instead. Close X. Items keep their single gold price everywhere else.
## Art: pack 39 (topup_panel, topup_button_shop), the shop's shop_button_dia and ui_button_close;
## plain boxes stand in for any that are missing.

signal closed

const Shop := preload("res://scripts/shop.gd")
const Art := preload("res://scripts/art.gd")
const ShopScreen := preload("res://scripts/shop_screen.gd")
const INK := Color("#2b2235")
## Pack 39 layout: the panel art (800x620) is shown at PANEL; the rest is inside it
const PANEL := Vector2(780, 604)
const SLOT := Rect2(73, 174, 629, 195)
const BTN := Rect2(154, 388, 485, 175)
const CLOSE := Rect2(646, 21, 130, 130)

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
	var panel_tex := Art.tex("topup_panel")
	if panel_tex:
		var t: TextureRect = main._image(panel_tex)
		t.stretch_mode = TextureRect.STRETCH_SCALE
		card = t
	else:
		card = _box(PANEL, Color("#3e9a93"), 50)
		var strip := _box(SLOT.size, Color("#f7e4c3"), 40)
		strip.position = SLOT.position
		card.add_child(strip)
	main._anchor(card, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-w / 2.0, -h / 2.0 + 26.0, w / 2.0, h / 2.0 + 26.0))
	card.pivot_offset = PANEL / 2.0
	add_child(card)
	# The missing gold: the coin + the number, centred in the cream slot
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = SLOT.position + Vector2(0, -4)
	row.size = SLOT.size
	card.add_child(row)
	var coin: Control = main._coin_icon(120)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	missing_l = main._label(112, INK, false)
	row.add_child(missing_l)
	# Pay with diamonds (the shop's teal button) or, short of diamonds, the SHOP button
	var pay_tex := Art.tex("shop_button_dia")
	if pay_tex:
		var pt: TextureRect = main._image(pay_tex)
		pt.stretch_mode = TextureRect.STRETCH_SCALE
		btn_pay = pt
	else:
		btn_pay = _pill(BTN.size, Color("#5bb8b0"))
	btn_pay.position = BTN.position
	btn_pay.size = BTN.size
	btn_pay.pivot_offset = BTN.size / 2.0
	card.add_child(btn_pay)
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 18)
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prow.position = Vector2(0, -10)
	prow.size = BTN.size
	btn_pay.add_child(prow)
	pay_icon = main._diamond_icon(112)
	pay_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prow.add_child(pay_icon)
	pay_l = main._label(92, Color.WHITE)
	prow.add_child(pay_l)
	var shop_tex := Art.tex("topup_button_shop")
	if shop_tex:
		var st: TextureRect = main._image(shop_tex)
		st.stretch_mode = TextureRect.STRETCH_SCALE
		btn_shop = st
	else:
		btn_shop = _pill(BTN.size, Color("#57cc99"))
		var sl: Label = main._label(72, Color.WHITE)
		sl.text = "SHOP"
		sl.position = Vector2(0, -8)
		sl.size = BTN.size
		btn_shop.add_child(sl)
	btn_shop.position = BTN.position
	btn_shop.size = BTN.size
	btn_shop.pivot_offset = BTN.size / 2.0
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
	missing_l.text = ShopScreen._num(missing)
	pay_l.text = str(_cost)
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


## Centres the window on `over` (the menu's stone card) so the card behind is fully covered
func _place(over: Control) -> void:
	var dy := 26.0
	if over and over.is_visible_in_tree():
		dy = over.get_global_rect().get_center().y - get_global_rect().get_center().y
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
