extends SceneTree
## Rendered width of every translation against its English text, in the game font chain the
## language really uses (Skippin One first, then the script fonts in that language's order).
##   godot --headless --path . --script res://tools/i18n/measure.gd -- --out=/tmp/widths.json
## Writes {lang: {key: width}} at font size 100, with "en" for the English keys. Placeholders
## are measured as two digits. tools/i18n/budget.py turns this into the length check.

const SIZE := 100


func _initialize() -> void:
	var out := "/tmp/widths.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
	var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/_source.json"))
	var font := load(Loc.GAME_FONT) as Font
	var re := RegEx.create_from_string("\\{[a-z_]+\\}")
	var res := {}
	for e in Loc.LANGS:
		var code := String(e[0])
		Loc.apply(code)
		var m := {}
		for k in src:
			var s := Loc.t(String(k)) if code != "en" else String(k)
			s = re.sub(s, "88", true)
			var w := 0.0
			for line in s.split("\n"):
				w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x)
			m[k] = snappedf(w, 0.1)
		res[code] = m
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(res))
	f.close()
	print("measured ", res.size(), " languages -> ", out)
	quit(0)
