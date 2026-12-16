extends RefCounted
## Crash-safe save files. A save is never written over the only good copy:
##   1. the new content goes to <file>.tmp and is read back to check it parses
##   2. the current file is copied to <file>.bak (the last good save)
##   3. <file>.tmp is renamed over <file> (an atomic replace on Android/iOS/Linux/macOS)
## If the app dies at any step, a complete file is still there: the old <file>, or <file>.bak,
## or a checked <file>.tmp. read() takes the first of <file>, <file>.tmp, <file>.bak that parses,
## so a cut write can no longer wipe progress (or bought diamonds).


## Loads `path` into cf, falling back to the temp file and the backup; OK when any copy parsed
static func read(path: String, cf: ConfigFile) -> Error:
	for p in [path, path + ".tmp", path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var c := ConfigFile.new()
		if c.load(p) == OK and not c.get_sections().is_empty():
			if p != path:
				push_warning("[save] %s unreadable, recovered from %s" % [path, p])
			cf.clear()
			for s in c.get_sections():
				for k in c.get_section_keys(s):
					cf.set_value(s, k, c.get_value(s, k))
			return OK
	return ERR_FILE_NOT_FOUND


## Writes cf to `path` without ever leaving it half written
static func write(path: String, cf: ConfigFile) -> Error:
	var tmp := path + ".tmp"
	var err := cf.save(tmp)
	if err != OK:
		push_error("[save] could not write %s (%d)" % [tmp, err])
		return err
	var check := ConfigFile.new()
	if check.load(tmp) != OK:
		push_error("[save] %s did not read back, keeping the old save" % tmp)
		return ERR_FILE_CORRUPT
	var g := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		# Keep the last good save before replacing it (only when it parses: never back up junk)
		var old := ConfigFile.new()
		if old.load(path) == OK and not old.get_sections().is_empty():
			DirAccess.copy_absolute(g, g + ".bak")
	err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), g)
	if err != OK:
		# Some platforms refuse to rename over an existing file: replace in two steps (the .bak
		# and the checked .tmp cover the moment in between)
		DirAccess.remove_absolute(g)
		err = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), g)
	return err
