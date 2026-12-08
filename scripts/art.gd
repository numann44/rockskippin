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


static func tex(id: String) -> Texture2D:
	var path := _path(id)
	if path == "":
		return null
	if _held.has(path):
		return _held[path]
	if _pending.has(path):
		# Already loading on a thread: wait for that load instead of starting another
		_pending.erase(path)
		var r := ResourceLoader.load_threaded_get(path) as Texture2D
		if r:
			_held[path] = r
			return r
	return load(path) as Texture2D


## Keeps exactly these images ready for one group (a screen or part of the game): loads the
## missing ones on a background thread and lets go of the group's earlier ones that are not in
## the list (unless another group still wants them). prefetch([], group) releases a group.
static func prefetch(ids: Array, group := "world") -> void:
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
