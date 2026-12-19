extends SceneTree
## Crash-safe saves (scripts/safe_save.gd): a cut or broken write never loses the last good save.
## Run headless:
##   godot --headless --path . --script res://tests/save_safety_check.gd

const SafeSave := preload("res://scripts/safe_save.gd")
const P := "user://save_safety_test.cfg"

var fails := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _clean() -> void:
	for f in [P, P + ".bak", P + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _cf(dia: int) -> ConfigFile:
	var c := ConfigFile.new()
	c.set_value("diamonds", "count", dia)
	c.set_value("gold", "coins", dia * 10)
	return c


func _read_dia() -> int:
	var c := ConfigFile.new()
	if SafeSave.read(P, c) != OK:
		return -1
	return int(c.get_value("diamonds", "count", -1))


func _initialize() -> void:
	_clean()
	_ok(SafeSave.write(P, _cf(100)) == OK and _read_dia() == 100, "first save written and read")
	_ok(not FileAccess.file_exists(P + ".tmp"), "no temp file left behind")
	_ok(SafeSave.write(P, _cf(250)) == OK and _read_dia() == 250, "second save replaces the first")
	var bak := ConfigFile.new()
	_ok(bak.load(P + ".bak") == OK and int(bak.get_value("diamonds", "count", 0)) == 100, "previous save kept as backup")

	# A write cut in the middle: the main file is left half written (garbage)
	var f := FileAccess.open(P, FileAccess.WRITE)
	f.store_string("[diamonds]\ncount=2")
	f.store_string("5\n[gold\ncoins=")
	f.close()
	_ok(_read_dia() == 100, "broken save: recovered from the backup (%d)" % _read_dia())

	# Main file gone, a checked temp file is there (app killed between write and rename)
	_clean()
	_cf(450).save(P + ".tmp")
	_ok(_read_dia() == 450, "missing save: recovered from the temp file")

	# Empty main file (zero bytes written)
	_clean()
	SafeSave.write(P, _cf(70))
	SafeSave.write(P, _cf(1000))
	FileAccess.open(P, FileAccess.WRITE).close()
	_ok(_read_dia() == 70, "empty save: backup used")
	# The next normal save heals everything and never backs up the empty file
	SafeSave.write(P, _cf(1030))
	_ok(_read_dia() == 1030, "next save heals")
	bak = ConfigFile.new()
	bak.load(P + ".bak")
	_ok(int(bak.get_value("diamonds", "count", 0)) == 70, "an empty file never becomes the backup")

	_clean()
	_ok(_read_dia() == -1, "fresh install: nothing to read")
	print("save_safety_check: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
