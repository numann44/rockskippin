extends RefCounted
## Finds images in art/ by file name (subfolders included).
## Example: tex("bg_lake_morning_sky") -> res://art/.../bg_lake_morning_sky.png
## Returns null when the file is missing; the game then draws a placeholder in code.
##
## prefetch() starts loading images on a background thread, so switching to a
## neighbouring background or throwable never stalls a frame decoding them.

const ROOT := "res://art"
const EXTS := ["png", "webp", "jpg", "jpeg", "svg"]

static var _index: Dictionary = {}
static var _scanned := false
## Paths with a background load in flight
static var _pending: Dictionary = {}
## Prefetched textures kept alive until prefetch() is called without them
static var _held: Dictionary = {}
## Group name -> {path: true} that the group wants kept
static var _groups: Dictionary = {}
## Single pictures asked for with request() (obstacles), loading on a thread: path -> true
static var _asked: Dictionary = {}
## Background loads only with a real renderer. Headless runs (tests) use the dummy renderer, whose
## texture list is not thread safe: a texture made on a loading thread while the main thread made
## another crashed about one headless test run in 300. Phones (OpenGL / Vulkan) are thread safe.
static var _threads := DisplayServer.get_name() != "headless"
## Probes (tests/startup_probe.gd) set trace: every image loaded on the main thread is logged
## as [id, ms] in trace_log
static var trace := false
static var trace_log: Array = []


static func _scan(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if d.current_is_dir():
			if not f.begins_with("."):
				_scan(path.path_join(f))
		else:
			# In exported builds files are listed with .import / .remap suffixes
			var fname := f.trim_suffix(".import").trim_suffix(".remap")
			if fname.get_extension().to_lower() in EXTS:
				_index[fname.get_basename()] = path.path_join(fname)
		f = d.get_next()
	d.list_dir_end()


static func _path(id: String) -> String:
	if not _scanned:
		_scanned = true
		_scan(ROOT)
	return _index.get(id, "")


## True when art/ has a picture with this id (nothing is loaded)
static func has(id: String) -> bool:
	return _path(id) != ""


## UI kit (pack 44, 2026-12-15): one shared set of panels, buttons, tiles and icons re-skins the
## older one-off UI pictures. ALIAS maps an old id to a kit picture used as is; TILES builds an icon
## button from a kit tile with a kit glyph on it (made once, then cached).
const ALIAS := {
	"ui_button_play_wide": "kit_button_primary",
	"ui_button_buy_wide": "kit_button_pay",
	"ui_button_buy_wide_off": "kit_button_off",
	"ui_card_stone": "kit_stone_card",
	"ui_button_close": "kit_button_close",
	"ui_panel_level_complete": "kit_panel",
	"missions_card": "kit_card",
	"missions_card_done": "kit_card_done",
	"missions_card_hard": "kit_card_selected",
	"missions_bar_back": "kit_bar_track",
	"missions_bar_fill_gold": "kit_bar_fill",
	"missions_bar_fill_green": "kit_bar_fill",
	"ui_button_x2_wide": "kit_button_pay",
	"ui_button_continue_diamond": "kit_button_secondary",
	"ui_button_continue_ad": "kit_button_primary",
	"ui_icon_ad": "icon_ad",
}
const TILES := {
	"ui_button_settings": ["kit_tile", "icon_settings"],
	"ui_button_shop": ["kit_tile_featured", "icon_shop"],
	"ui_button_maps": ["kit_tile", "icon_worlds"],
	"ui_button_album": ["kit_tile", "icon_album"],
	"ui_button_missions": ["kit_tile", "icon_daily"],
	"ui_button_help": ["kit_tile", "icon_help"],
	"ui_button_rate": ["kit_tile", "icon_rate"],
	"ui_button_music_on": ["kit_tile", "icon_music"],
	"ui_button_music_off": ["kit_tile_off", "icon_music_off"],
	"ui_button_sound_on": ["kit_tile", "icon_sound"],
	"ui_button_sound_off": ["kit_tile_off", "icon_sound_off"],
	"ui_button_notify_on": ["kit_tile", "icon_notify"],
	"ui_button_notify_off": ["kit_tile_off", "icon_notify_off"],
	"ui_button_back": ["kit_tile", "icon_back"],
	"ui_button_next": ["kit_tile", "icon_arrow"],
	"ui_button_home": ["kit_tile", "icon_home"],
	"ui_button_retry": ["kit_tile", "icon_retry"],
	"ui_button_pause": ["kit_tile", "icon_pause"],
	"ui_button_play": ["kit_tile", "icon_play"],
	"ui_button_mail": ["kit_tile", "icon_mail"],
}
## The glyph's share of the tile, and how far up it sits (the tile has a pressable base edge)
const TILE_ICON := 0.66
const TILE_LIFT := 0.035
static var _built: Dictionary = {}


static func _tile(id: String) -> Texture2D:
	if _built.has(id):
		return _built[id]
	var parts: Array = TILES[id]
	var t := _plain(String(parts[0]))
	var g := _plain(String(parts[1]))
	if t == null or g == null:
		return null
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var gi := g.get_image()
	if gi.is_compressed():
		gi.decompress()
	gi.convert(Image.FORMAT_RGBA8)
	var side := int(img.get_width() * TILE_ICON)
	gi.resize(side, side, Image.INTERPOLATE_LANCZOS)
	var at := Vector2i((img.get_width() - side) / 2, (img.get_height() - side) / 2 - int(img.get_height() * TILE_LIFT))
	img.blend_rect(gi, Rect2i(Vector2i.ZERO, gi.get_size()), at)
	var out := ImageTexture.create_from_image(img)
	_built[id] = out
	return out


static func tex(id: String) -> Texture2D:
	if ALIAS.has(id) and has(String(ALIAS[id])):
		return _plain(String(ALIAS[id]))
	if TILES.has(id) and has("kit_tile"):
		return _tile(id)
	return _plain(id)


static func _plain(id: String) -> Texture2D:
	var path := _path(id)
	if path == "":
		return null
	if _held.has(path):
		return _held[path]
	if _asked.has(path):
		_asked.erase(path)
		var a := ResourceLoader.load_threaded_get(path) as Texture2D
		if a:
			return a
	if _pending.has(path):
		# Already loading on a thread: wait for that load instead of starting another
		_pending.erase(path)
		var r := ResourceLoader.load_threaded_get(path) as Texture2D
		if r:
			_held[path] = r
			return r
	if trace:
		var t0 := Time.get_ticks_usec()
		var t := load(path) as Texture2D
		trace_log.append([id, (Time.get_ticks_usec() - t0) / 1000.0])
		return t
	return load(path) as Texture2D


## Keeps exactly these images ready for one group (a screen or part of the game): loads the
## missing ones on a background thread and lets go of the group's earlier ones that are not in
## the list (unless another group still wants them). prefetch([], group) releases a group.
static func prefetch(ids: Array, group := "world") -> void:
	if not _threads:
		return
	var keep := {}
	for id in ids:
		var path := _path(String(id))
		if path != "":
			keep[path] = true
	if keep.is_empty():
		_groups.erase(group)
	else:
		_groups[group] = keep
	var wanted := {}
	for g in _groups:
		wanted.merge(_groups[g])
	for path in _held.keys():
		if not wanted.has(path):
			_held.erase(path)
	# Move finished background loads into the held set; drop unwanted ones once done
	for path in _pending.keys():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.erase(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var r := ResourceLoader.load_threaded_get(path)
			if wanted.has(path) and r:
				_held[path] = r
	for path in keep:
		if _held.has(path) or _pending.has(path):
			continue
		if ResourceLoader.has_cached(path):
			_held[path] = ResourceLoader.load(path)
		elif ResourceLoader.load_threaded_request(path) == OK:
			_pending[path] = true


## True when pictures load on background threads (not in headless test runs)
static func threaded() -> bool:
	return _threads


## Starts loading one picture on a background thread (nothing is kept: take() hands it over).
## Used for pictures needed a moment later, like an obstacle made one skip before it shows.
static func request(id: String) -> void:
	var path := _path(id)
	if not _threads or path == "" or _held.has(path) or _pending.has(path) or _asked.has(path):
		return
	if ResourceLoader.has_cached(path):
		return
	if ResourceLoader.load_threaded_request(path) == OK:
		_asked[path] = true


## The picture asked for with request(): null while it is still loading, unless wait (then it is
## finished on the spot). Pictures never requested load on the spot.
static func take(id: String, wait := false) -> Texture2D:
	var path := _path(id)
	if path != "" and _asked.has(path) and not wait \
			and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	return tex(id)
