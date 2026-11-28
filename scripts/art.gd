extends RefCounted
## Finds images in art/ by file name (subfolders included).
## Example: tex("bg_lake_morning_sky") -> res://art/.../bg_lake_morning_sky.png
## Returns null when the file is missing; the game then draws a placeholder in code.

const ROOT := "res://art"
const EXTS := ["png", "webp", "jpg", "jpeg", "svg"]

static var _index: Dictionary = {}
static var _scanned := false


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


static func tex(id: String) -> Texture2D:
	if not _scanned:
		_scanned = true
		_scan(ROOT)
	if _index.has(id):
		return load(_index[id]) as Texture2D
	return null
