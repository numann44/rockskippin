extends SceneTree
## Guards the art that was moved out of the shipped tree to make the app smaller (art_unused/,
## see art_unused/README.md). Every picture there must still be one the game never draws, and
## none of them may be visible to the game any more. Fails when code starts asking for one again
## (then move that picture back into art/).
##   godot --headless --path . --script res://tests/unused_art_check.gd

const Art := preload("res://scripts/art.gd")
const Biomes := preload("res://scripts/biomes.gd")
const BiomeFx := preload("res://scripts/biome_fx.gd")
const Obstacles := preload("res://scripts/obstacles.gd")

## Older art that a screen only uses when the named UI kit (pack 44) pictures are missing
const KIT_SUPERSEDED := {
	"shop_board": ["kit_panel"], "shop_card_pack": ["kit_panel"], "shop_card_gold": ["kit_panel"],
	"shop_card_free": ["kit_panel"], "shop_card_no_ads": ["kit_panel"], "shop_card_no_ads_owned": ["kit_panel"],
	"shop_button_price": ["kit_panel"], "shop_button_dia": ["kit_panel"], "shop_button_ad": ["kit_panel"],
	"missions_button_swap": ["kit_button_primary", "kit_button_secondary"],
	"missions_button_collect": ["kit_button_primary", "kit_panel"],
	"login_panel": ["kit_panel", "rate_heart_scene"],
	"rate_card": ["kit_panel", "rate_heart_scene"],
	"ui_button_rate_wide": ["kit_panel", "rate_heart_scene"],
}

var fails := 0
var code := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("FAIL  " + what)
		fails += 1


func _run() -> void:
	code = _code_without_comments("res://scripts")
	var ids := []
	_walk(ProjectSettings.globalize_path("res://art_unused"), ids)
	_check(ids.size() > 100, "art_unused holds the moved pictures (%d)" % ids.size())
	var maps: Array = Biomes.PROFILES.keys()
	for id in ids:
		_check(not Art.has(id), "%s is not visible to the game" % id)
		_check(_why_unused(id, maps) != "", "%s is still unused" % id)
	print("checked %d moved pictures" % ids.size())
	print("PASS  unused art" if fails == 0 else "FAIL  unused art (%d)" % fails)
	quit(1 if fails > 0 else 0)


## The reason a moved picture is never drawn, or "" when the game could ask for it now
func _why_unused(id: String, maps: Array) -> String:
	for m in maps:
		if id.begins_with("fx_%s_" % m):
			# Map effect switched off in biome_fx.gd
			return "UNUSED" if id.trim_prefix("fx_%s_" % m) in BiomeFx.UNUSED else ""
		if id.begins_with("amb_%s_" % m):
			# Moving prop that the map's ambient list does not use
			var n := int(id.trim_prefix("amb_%s_" % m))
			for a in Biomes.profile(m).get("ambient", []):
				if int(a["n"]) == n:
					return ""
			return "ambient"
	if Art.ALIAS.has(id):
		return "alias" if Art.has(String(Art.ALIAS[id])) else ""
	if Art.TILES.has(id):
		return "tile" if Art.has("kit_tile") and Art.has(String(Art.TILES[id][1])) else ""
	if id.begins_with("obstacle_"):
		# Old LONG art, only a fallback for a creature without its own picture
		for k in Obstacles.ALL:
			var c: Dictionary = Obstacles.ALL[k]
			if String(c.get("fallback", "")) == id and not Art.has(k):
				return ""
		return "fallback"
	if id.begins_with("login_tile"):
		# Daily gift tiles: the UI kit card is used whenever it is there
		return "kit_card" if Art.has("kit_card") else ""
	if KIT_SUPERSEDED.has(id):
		# Pre-kit art: the screen builds the UI kit version whenever these kit pictures are there
		for k in KIT_SUPERSEDED[id]:
			if not Art.has(String(k)):
				return ""
		return "kit"
	if id == "ui_fly_badge":
		return "wings" if Art.has("ui_fly_wings") else ""
	if id.begins_with("ui_fly_pip_"):
		return "feather" if Art.has(id.replace("ui_fly_pip_", "ui_fly_feather_")) else ""
	# Everything else: no script names it (comments aside) or builds it with a known suffix
	if _named(id):
		return ""
	if id.ends_with("_top") and code.contains("\"_top\""):
		return ""
	if id.begins_with("buoy_") and code.contains("\"buoy_"):
		return ""
	return "not named"


func _named(id: String) -> bool:
	var re := RegEx.new()
	re.compile("(?<![A-Za-z0-9_])" + id + "(?![A-Za-z0-9_])")
	return re.search(code) != null


func _walk(path: String, out: Array) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if d.current_is_dir():
			_walk(path.path_join(n), out)
		elif n.ends_with(".png"):
			out.append(n.get_basename())
		n = d.get_next()


func _code_without_comments(path: String) -> String:
	var out := ""
	for f in DirAccess.get_files_at(path):
		if not f.ends_with(".gd"):
			continue
		for line in FileAccess.get_file_as_string(path.path_join(f)).split("\n"):
			# Drop a trailing comment (a # outside a string)
			var in_str := false
			var cut := line.length()
			for i in line.length():
				var ch := line[i]
				if ch == "\"":
					in_str = not in_str
				elif ch == "#" and not in_str:
					cut = i
					break
			out += line.substr(0, cut) + "\n"
	return out
