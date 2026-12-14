extends Control
## RATE US card, opened by the player from the RATE button on the menu (never by itself).
## Kept plain on purpose: the game's own board (login_panel) with its ribbon (login_banner) and
## close X, the Heart stone alone in the middle as the one loving touch, one short line, then RATE
## (same green pill as PLAY: opens the store's review page) and a small envelope button
## (ui_button_mail, the menu's icon button style: opens the mail app).
## Taps act on release, and only for a finger that went down while the card was up.

signal closed

const Art := preload("res://scripts/art.gd")
const TEXT_DARK := Color("#2b2235")
const TEXT_PANEL := Color("#4a3328")
const W := 880.0
const H := 960.0
const HERO := 400.0
const HERO_Y := 100.0
## The one line under the stone (game voice, a few words)
const LINE := "Thanks for skipping!"

## main.gd, for its helpers (labels, images, buttons, sounds) and the rate logic
var main: Node
var card: Control
var hero: Control
var line: Label
var btn_rate: Control
var btn_mail: Control
var btn_close: Control
var _armed := false
var _t := 0.0


func build() -> void:
	main._anchor(self, Vector4(0, 0, 1, 1), Vector4.ZERO)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var np := NinePatchRect.new()
	np.texture = Art.tex("login_panel")
	np.patch_margin_left = 110
	np.patch_margin_right = 110
	np.patch_margin_top = 120
	np.patch_margin_bottom = 150
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card = np
	main._anchor(card, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-W / 2.0, -H / 2.0 + 40.0, W / 2.0, H / 2.0 + 40.0))
	card.pivot_offset = Vector2(W, H) / 2.0
	add_child(card)
	# The Heart stone, alone, in the middle
	hero = main._image(Art.tex("stone_heart_happy"))
	hero.size = Vector2(HERO, HERO)
	hero.position = Vector2((W - HERO) / 2.0, HERO_Y)
	hero.pivot_offset = hero.size / 2.0
	card.add_child(hero)
	line = main._label(60, TEXT_PANEL, false)
	line.text = LINE
	line.position = Vector2(40, 470)
	line.size = Vector2(W - 80.0, 90)
	card.add_child(line)
	# RATE (the PLAY button's green pill) with the envelope beside it
	btn_rate = main._wide_button("ui_button_rate_wide", "RATE", Color("#57cc99"), 520, 180)
	btn_rate.size = Vector2(520, 180)
	btn_rate.position = Vector2((W - 520.0 - 30.0 - 180.0) / 2.0, 600.0)
	card.add_child(btn_rate)
	btn_mail = main._icon_button("ui_button_mail", "mail", true)
	btn_mail.custom_minimum_size = Vector2(180, 180)
	btn_mail.size = Vector2(180, 180)
	btn_mail.pivot_offset = Vector2(90, 90)
	btn_mail.position = Vector2(btn_rate.position.x + 520.0 + 30.0, 600.0)
	card.add_child(btn_mail)
	# Ribbon over the top edge, X on the top-right corner (as on the DAILY GIFT board)
	var banner: TextureRect = main._image(Art.tex("login_banner"))
	banner.size = Vector2(700, 212)
	banner.position = Vector2((W - 700.0) / 2.0, -130.0)
	var bl: Label = main._label(78, TEXT_DARK, false)
	bl.text = "RATE US"
	bl.set_anchors_preset(Control.PRESET_FULL_RECT)
	bl.offset_bottom = -14
	banner.add_child(bl)
	card.add_child(banner)
	btn_close = main._image(Art.tex("ui_button_close"))
	btn_close.size = Vector2(130, 130)
	btn_close.position = Vector2(W - 100.0, -36.0)
	btn_close.pivot_offset = Vector2(65, 65)
	card.add_child(btn_close)
	visible = false


func open() -> void:
	_armed = false
	_t = 0.0
	visible = true
	modulate.a = 0.0
	card.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not visible:
		return
	_armed = false
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void:
		visible = false
		closed.emit())


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	# A slow, gentle bob; nothing else moves
	hero.position.y = HERO_Y + sin(_t * 2.2) * 7.0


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
	# Nothing under the card takes the touch while it is up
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
	elif _hit(btn_rate, pos):
		main._press(btn_rate)
		main._rate_open_store()
	elif _hit(btn_mail, pos):
		main._press(btn_mail)
		main._rate_open_mail()
