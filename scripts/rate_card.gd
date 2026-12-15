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
var hero_y := 0.0


## Layout being tried (user picks one): 0 = board with ribbon (first version), 1 = MASCOT (big
## Heart stone over a compact card, one line, wide RATE, small envelope), 2 = STARS (stone over a
## compact card, five stars that all open the store page), 3 = SHEET (low wide card, stone on the
## left, line + RATE + envelope on the right)
var layout := 0
var stars: Array[Control] = []


func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	stars.clear()
	btn_mail = null
	btn_rate = null
	main._anchor(self, Vector4(0, 0, 1, 1), Vector4.ZERO)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# The UI kit card (pack 44) wins; then the designed card (art pack 37 v3)
	if Art.has("kit_panel") and Art.tex("rate_heart_scene") != null:
		_build_kit()
		visible = false
		return
	if Art.tex("rate_card") != null:
		_build_art()
		visible = false
		return
	match layout:
		1:
			_build_mascot()
		2:
			_build_stars()
		3:
			_build_sheet()
		_:
			_build_board()
	visible = false


func _panel(w: float, h: float, anchors: Vector4, offsets: Vector4) -> void:
	var np := NinePatchRect.new()
	np.texture = Art.tex("login_panel")
	np.patch_margin_left = 110
	np.patch_margin_right = 110
	np.patch_margin_top = 120
	np.patch_margin_bottom = 150
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card = np
	main._anchor(card, anchors, offsets)
	card.pivot_offset = Vector2(w, h) / 2.0
	add_child(card)


func _hero_at(size: float, pos: Vector2) -> void:
	hero = main._image(Art.tex("stone_heart_happy"))
	hero.size = Vector2(size, size)
	hero.position = pos
	hero.pivot_offset = hero.size / 2.0
	hero_y = pos.y
	card.add_child(hero)


func _close_at(pos: Vector2, size := 130.0) -> void:
	btn_close = main._image(Art.tex("ui_button_close"))
	btn_close.size = Vector2(size, size)
	btn_close.position = pos
	btn_close.pivot_offset = Vector2(size, size) / 2.0
	card.add_child(btn_close)


func _rate_btn(w: float, h: float, pos: Vector2) -> void:
	btn_rate = main._wide_button("ui_button_rate_wide", "RATE", Color("#57cc99"), w, h)
	btn_rate.size = Vector2(w, h)
	btn_rate.position = pos
	card.add_child(btn_rate)


func _mail_btn(size: float, pos: Vector2) -> void:
	btn_mail = main._icon_button("ui_button_mail", "mail", true)
	btn_mail.custom_minimum_size = Vector2(size, size)
	btn_mail.size = Vector2(size, size)
	btn_mail.pivot_offset = Vector2(size, size) / 2.0
	btn_mail.position = pos
	card.add_child(btn_mail)


## Art pack 37 v3: the designed card (Heart stone, scene, "RATE US" and the line are in the art),
## shown at 90% (900 x 1170, centered) as in the preview; RATE (word in the art), the envelope and
## the game's close X sit where the preview put them (card canvas coordinates x 0.9).
const ART_SCALE := 0.9

func _build_art() -> void:
	var w := 1000.0 * ART_SCALE
	var h := 1300.0 * ART_SCALE
	var img: TextureRect = main._image(Art.tex("rate_card"))
	card = img
	main._anchor(card, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-w / 2.0, -h / 2.0, w / 2.0, h / 2.0))
	card.pivot_offset = Vector2(w, h) / 2.0
	add_child(card)
	hero = null
	btn_rate = main._wide_button("ui_button_rate_wide", "", Color("#57cc99"), 640 * ART_SCALE, 220 * ART_SCALE)
	btn_rate.size = Vector2(640, 220) * ART_SCALE
	btn_rate.position = Vector2(68, 874) * ART_SCALE
	card.add_child(btn_rate)
	_mail_btn(200 * ART_SCALE, Vector2(726, 884) * ART_SCALE)
	_close_at(Vector2(781, 121) * ART_SCALE, 159 * ART_SCALE)


## UI kit (pack 44): the shared panel with the RATE US plate, the Heart stone scene (no words in
## the art), the line in the game font, RATE (primary) and the envelope tile, and the round X
const KIT_W := 860.0
const KIT_H := 960.0

func _build_kit() -> void:
	card = main.kit_panel()
	main._anchor(card, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-KIT_W / 2.0, -KIT_H / 2.0 + 40.0, KIT_W / 2.0, KIT_H / 2.0 + 40.0))
	card.pivot_offset = Vector2(KIT_W, KIT_H) / 2.0
	add_child(card)
	main.kit_title(card, "RATE US", KIT_W)
	var scene: TextureRect = main._image(Art.tex("rate_heart_scene"))
	scene.size = Vector2(680, 323)
	scene.position = Vector2((KIT_W - 680.0) / 2.0, 120)
	card.add_child(scene)
	hero = null
	line = main._label(60, TEXT_PANEL, false)
	line.text = LINE
	line.position = Vector2(60, 462)
	line.size = Vector2(KIT_W - 120.0, 90)
	card.add_child(line)
	btn_rate = main.kit_button("primary", "RATE", 470, 170, 76)
	btn_rate.position = Vector2(80, 590)
	card.add_child(btn_rate)
	_mail_btn(170, Vector2(KIT_W - 80.0 - 170.0, 590))
	_close_at(Vector2(KIT_W - 96.0, -66), 150)


## 0: the first version (gift board, ribbon, stone, line, RATE + envelope)
func _build_board() -> void:
	var w := 880.0
	var h := 960.0
	_panel(w, h, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-w / 2.0, -h / 2.0 + 40.0, w / 2.0, h / 2.0 + 40.0))
	_hero_at(400.0, Vector2((w - 400.0) / 2.0, 100.0))
	line = main._label(60, TEXT_PANEL, false)
	line.text = LINE
	line.position = Vector2(40, 470)
	line.size = Vector2(w - 80.0, 90)
	card.add_child(line)
	_rate_btn(520, 180, Vector2((w - 730.0) / 2.0, 600.0))
	_mail_btn(180, Vector2((w - 730.0) / 2.0 + 550.0, 600.0))
	var banner: TextureRect = main._image(Art.tex("login_banner"))
	banner.size = Vector2(700, 212)
	banner.position = Vector2((w - 700.0) / 2.0, -130.0)
	var bl: Label = main._label(78, TEXT_DARK, false)
	bl.text = "RATE US"
	bl.set_anchors_preset(Control.PRESET_FULL_RECT)
	bl.offset_bottom = -14
	banner.add_child(bl)
	card.add_child(banner)
	_close_at(Vector2(w - 100.0, -36.0))


## 1: MASCOT. The Heart stone, big, sits on top of a compact card; one line in the game's display
## lettering, one wide RATE, a small envelope under it. No ribbon.
func _build_mascot() -> void:
	var w := 800.0
	var h := 660.0
	_panel(w, h, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-w / 2.0, -h / 2.0 + 150.0, w / 2.0, h / 2.0 + 150.0))
	_hero_at(560.0, Vector2((w - 560.0) / 2.0, -400.0))
	line = main._label(76, Color.WHITE)
	line.text = LINE
	line.position = Vector2(30, 110)
	line.size = Vector2(w - 60.0, 110)
	card.add_child(line)
	_rate_btn(560, 180, Vector2((w - 560.0) / 2.0, 260.0))
	_mail_btn(110, Vector2((w - 110.0) / 2.0, 470.0))
	_close_at(Vector2(w - 96.0, -34.0), 116.0)


## 2: STARS. Stone on top of a compact card and five stars; every star opens the same store page
## (no vote of ours is kept or filtered). No text, no envelope (feedback goes to the help screen).
func _build_stars() -> void:
	var w := 820.0
	var h := 520.0
	_panel(w, h, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-w / 2.0, -h / 2.0 + 150.0, w / 2.0, h / 2.0 + 150.0))
	_hero_at(500.0, Vector2((w - 500.0) / 2.0, -360.0))
	var sz := 124.0
	var gap := 12.0
	var x0 := (w - (sz * 5.0 + gap * 4.0)) / 2.0
	for i in 5:
		var st: TextureRect = main._image(Art.tex("ui_star_full"))
		st.size = Vector2(sz, sz)
		st.position = Vector2(x0 + i * (sz + gap), 190.0)
		st.pivot_offset = st.size / 2.0
		card.add_child(st)
		stars.append(st)
	_close_at(Vector2(w - 96.0, -34.0), 116.0)


## 3: SHEET. A low, wide card near the bottom of the screen; the stone peeks over its top-left,
## the line, RATE and a small envelope sit on the right. No ribbon.
func _build_sheet() -> void:
	var w := 1000.0
	var h := 560.0
	_panel(w, h, Vector4(0.5, 1.0, 0.5, 1.0), Vector4(-w / 2.0, -h - 260.0, w / 2.0, -260.0))
	_hero_at(540.0, Vector2(-20.0, -130.0))
	line = main._label(66, Color.WHITE)
	line.text = "Thanks for\nskipping!"
	line.position = Vector2(460, 70)
	line.size = Vector2(480, 190)
	card.add_child(line)
	_rate_btn(340, 160, Vector2(470, 300))
	_mail_btn(120, Vector2(830, 320))
	_close_at(Vector2(w - 96.0, -34.0), 116.0)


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
	# A slow, gentle bob; nothing else moves (the designed card has its stone in the art)
	if hero == null:
		return
	hero.position.y = hero_y + sin(_t * 2.2) * 7.0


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
	elif btn_rate and _hit(btn_rate, pos):
		main._press(btn_rate)
		main._rate_open_store()
	elif btn_mail and _hit(btn_mail, pos):
		main._press(btn_mail)
		main._rate_open_mail()
	else:
		for st in stars:
			if _hit(st, pos):
				main._press(st)
				main._rate_open_store()
				return
