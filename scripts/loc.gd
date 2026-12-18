class_name Loc
extends RefCounted
## The game's languages (2026-12-17). English is the source: every player-facing string in the code
## is written in English, and that English text is the key. i18n/<code>.json maps each English key
## to its translation; a missing key stays English.
##
## - First launch: the phone's language (OS locale), English if it is not one of LANGS.
## - SETTINGS > LANGUAGE: the player's pick, saved in save.cfg [settings] lang, wins over the phone.
## - Tests and screenshots: --lang=<code>.
##
## Labels translate themselves (Godot auto-translate: a Label whose text is exactly a key shows the
## translation). Text put together from parts ("DAY 3", mission lines) goes through f(), drawn text
## through t().
##
## Fonts: Skippin One (Lilita One plus the accented Latin letters it lacks, tools/build_skippin_font.py)
## is the game font; other scripts come from fallback fonts in art/fonts, cut down to the letters
## the game uses (tools/subset_fonts.py). The current language's font is tried first.

const SafeSave := preload("res://scripts/safe_save.gd")
const SAVE_PATH := "user://save.cfg"
const GAME_FONT := "res://art/fonts/SkippinOne-Regular.ttf"

## [code, name in its own language, font group]
const LANGS := [
	["en", "English", "latin"],
	["tr", "Türkçe", "latin"],
	["es", "Español", "latin"],
	["pt_BR", "Português", "latin"],
	["fr", "Français", "latin"],
	["de", "Deutsch", "latin"],
	["it", "Italiano", "latin"],
	["ru", "Русский", "cyrillic"],
	["pl", "Polski", "latin"],
	["id", "Bahasa Indonesia", "latin"],
	["ja", "日本語", "ja"],
	["ko", "한국어", "ko"],
	["zh_CN", "简体中文", "zh_CN"],
	["zh_TW", "繁體中文", "zh_TW"],
	["ar", "العربية", "arabic"],
	["hi", "हिन्दी", "devanagari"],
	["vi", "Tiếng Việt", "latin"],
	["th", "ไทย", "thai"],
	["nl", "Nederlands", "latin"],
	["uk", "Українська", "cyrillic"],
	["ms", "Bahasa Melayu", "latin"],
	["fil", "Filipino", "latin"],
	["fa", "فارسی", "arabic"],
	["bn", "বাংলা", "bengali"],
	["ur", "اردو", "arabic"],
	["sv", "Svenska", "latin"],
	["el", "Ελληνικά", "greek"],
	["cs", "Čeština", "latin"],
	["hu", "Magyar", "latin"],
	["ro", "Română", "latin"],
	["da", "Dansk", "latin"],
	["nb", "Norsk", "latin"],
	["fi", "Suomi", "latin"],
	["he", "עברית", "hebrew"],
	["bg", "Български", "cyrillic"],
	["sk", "Slovenčina", "latin"],
	["hr", "Hrvatski", "latin"],
	["sr", "Српски", "cyrillic"],
	["ca", "Català", "latin"],
	["lt", "Lietuvių", "latin"],
	["lv", "Latviešu", "latin"],
	["et", "Eesti", "latin"],
	["sl", "Slovenščina", "latin"],
	["ta", "தமிழ்", "tamil"],
	["te", "తెలుగు", "telugu"],
	["mr", "मराठी", "devanagari"],
	["gu", "ગુજરાતી", "gujarati"],
	["sw", "Kiswahili", "latin"],
	["kk", "Қазақша", "cyrillic"],
	["az", "Azərbaycanca", "latin"],
]

## Font file per group (after the game font). Order = the order they are tried when the current
## language's own group does not have a letter (the language list shows every script at once).
const FONTS := {
	"cyrillic": "res://art/fonts/FiraSansCondensed-Black.ttf",
	"greek": "res://art/fonts/FiraSansCondensed-Black.ttf",
	"ja": "res://art/fonts/MPLUSRounded1c-Black.ttf",
	"ko": "res://art/fonts/Jua-Regular.ttf",
	"zh_CN": "res://art/fonts/NotoSansSC-Black.ttf",
	"zh_TW": "res://art/fonts/NotoSansTC-Black.ttf",
	"arabic": "res://art/fonts/BalooBhaijaan2-ExtraBold.ttf",
	"hebrew": "res://art/fonts/Fredoka-Bold.ttf",
	"devanagari": "res://art/fonts/Baloo2-ExtraBold.ttf",
	"bengali": "res://art/fonts/BalooDa2-ExtraBold.ttf",
	"tamil": "res://art/fonts/BalooThambi2-ExtraBold.ttf",
	"telugu": "res://art/fonts/BalooTammudu2-ExtraBold.ttf",
	"gujarati": "res://art/fonts/BalooBhai2-ExtraBold.ttf",
	"thai": "res://art/fonts/Kanit-Bold.ttf",
}

## Languages written right to left (text only; the screens keep their layout)
const RTL := ["ar", "fa", "ur", "he"]
## Languages written without spaces between words (a line may break between any two letters)
const NO_SPACES := ["ja", "zh_CN", "zh_TW", "th"]

static var lang := "en"
static var picked := ""
## Set when the scene reloads for a language change, so the menu opens with SETTINGS showing
static var reopen_settings := false
static var _tr: Translation


## Picks the language (command line, saved pick, phone) and loads its text and fonts. Call once,
## before any screen is built.
static func setup() -> void:
	if reopen_settings:
		return
	var code := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			code = a.get_slice("=", 1)
	if code == "":
		var cf := ConfigFile.new()
		if SafeSave.read(SAVE_PATH, cf) == OK:
			picked = String(cf.get_value("settings", "lang", ""))
		code = picked
	if index_of(code) < 0:
		code = detect(OS.get_locale())
	apply(code)


## The phone's locale ("tr_TR", "zh_Hant_TW", "pt-BR"...) -> one of LANGS, or "en"
static func detect(locale: String) -> String:
	var l := locale.replace("-", "_")
	var parts := l.split("_")
	var base := parts[0].to_lower()
	match base:
		"zh":
			for p in parts:
				if p in ["TW", "HK", "MO", "Hant", "hant", "tw", "hk", "mo"]:
					return "zh_TW"
			return "zh_CN"
		"pt":
			return "pt_BR"
		"no", "nn", "nb":
			return "nb"
		"tl", "fil":
			return "fil"
		"iw", "he":
			return "he"
		"in", "id":
			return "id"
	return base if index_of(base) >= 0 else "en"


static func index_of(code: String) -> int:
	for i in LANGS.size():
		if LANGS[i][0] == code:
			return i
	return -1


static func apply(code: String) -> void:
	lang = code if index_of(code) >= 0 else "en"
	if _tr != null:
		TranslationServer.remove_translation(_tr)
		_tr = null
	if lang != "en":
		_tr = _load(lang)
		if _tr != null:
			TranslationServer.add_translation(_tr)
	TranslationServer.set_locale(lang)
	_apply_fonts()


static func _load(code: String) -> Translation:
	var path := "res://i18n/%s.json" % code
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return null
	var t := Translation.new()
	t.locale = code
	for k in data:
		var v = data[k]
		if typeof(v) == TYPE_STRING and String(v) != "":
			t.add_message(String(k), _keep_words(code, String(v)))
	return t


## Korean wraps between words, never inside one ("플레이", "80번"): the line breaker may split
## between any two Hangul syllables, so a word joiner (no width, no glyph) goes between every
## Hangul syllable and the letter next to it in the same word
## (Also: a hyphenated suffix after a filled-in part never wraps on its own.)
## In a right-to-left language a fraction ("{n} / {all}") is isolated left to right, so it reads
## "620 / 1000" as written and not "1000 / 620"
static func _keep_words(code: String, v: String) -> String:
	# A suffix joined to a filled-in name or number with a hyphen ("{map}-ல்", "{n}-КҮН") stays on its
	# line: a word joiner after the hyphen
	v = v.replace("}-", "}-\u2060")
	if code in RTL:
		var fr := RegEx.create_from_string("(\\{\\w+\\}) / (\\{\\w+\\})")
		return fr.sub(v, "\u2066$1 / $2\u2069", true)
	if code != "ko":
		return v
	var re := RegEx.create_from_string("(?<=\\S)(?=[\\x{AC00}-\\x{D7A3}])|(?<=[\\x{AC00}-\\x{D7A3}])(?=\\S)")
	return re.sub(v, "\u2060", true)


static func _apply_fonts() -> void:
	var game := load(GAME_FONT) as FontFile
	if game == null:
		return
	var group := String(LANGS[index_of(lang)][2])
	var order: Array[String] = []
	if FONTS.has(group):
		order.append(FONTS[group])
	for g in FONTS:
		var p: String = FONTS[g]
		if not p in order:
			order.append(p)
	var fb: Array[Font] = []
	for p in order:
		if ResourceLoader.exists(p):
			var f := load(p) as Font
			if f != null:
				fb.append(f)
	game.fallbacks = fb


## Saves the player's pick (wins over the phone's language from now on)
static func save_pick(code: String) -> void:
	picked = code
	var cf := ConfigFile.new()
	SafeSave.read(SAVE_PATH, cf)
	cf.set_value("settings", "lang", code)
	SafeSave.write(SAVE_PATH, cf)


static func name_of(code: String) -> String:
	var i := index_of(code)
	return String(LANGS[i][1]) if i >= 0 else code


static func is_rtl() -> bool:
	return lang in RTL


## The translation of one English key
## Text made only of digits and signs ("14 / 34", "+25") shown in a right-to-left language would take
## that direction and read "34 / 14": an invisible left-to-right mark in front keeps it as written
static func ltr(s: String) -> String:
	return ("\u200E" + s) if is_rtl() else s


static func t(s: String) -> String:
	if lang == "en" or s == "":
		return s
	return String(TranslationServer.translate(s))


## A translated template with {name} parts filled in, e.g. f("DAY {n}", {"n": 3})
static func f(s: String, args: Dictionary) -> String:
	var out := t(s)
	for k in args:
		out = out.replace("{%s}" % k, str(args[k]))
	return out


## How far the ink of `s` (as shown in the game font chain) reaches below the baseline, in pixels
static func ink_below(s: String, fs: int) -> float:
	return maxf(0.0, ink_span(s, fs).y)


## The ink of `s` in the game font chain, up and down from the baseline: x = top (negative is above
## the baseline), y = bottom
static func ink_span(s: String, fs: int) -> Vector2:
	var font := load(GAME_FONT) as Font
	if font == null or s == "":
		return Vector2.ZERO
	var ts := TextServerManager.get_primary_interface()
	var tl := TextLine.new()
	tl.add_string(s, font, fs)
	var top := INF
	var low := -INF
	for g in ts.shaped_text_get_glyphs(tl.get_rid()):
		var frid: RID = g["font_rid"]
		if frid.is_valid() and int(g["index"]) != 0:
			var off: Vector2 = ts.font_get_glyph_offset(frid, Vector2i(fs, 0), int(g["index"]))
			var sz: Vector2 = ts.font_get_glyph_size(frid, Vector2i(fs, 0), int(g["index"]))
			if sz.y > 0:
				var y0 := (g["offset"] as Vector2).y + off.y
				top = minf(top, y0)
				low = maxf(low, y0 + sz.y)
	return Vector2(top, low) if top < INF else Vector2.ZERO
