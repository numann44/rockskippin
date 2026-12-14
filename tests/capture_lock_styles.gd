extends SceneTree
## Screenshots of the menu stone card for a few locked throwables: the shipped look ("current",
## full colour + small padlock) and a few alternative locked-look styles for comparison. Needs a window; never writes the real save. Run:
##   godot --path . --resolution 1080x2340 --script res://tests/capture_lock_styles.gd -- --out=/tmp/lock

const STONES := ["obj_pancake", "obj_vinyl", "obj_golden_stone", "obj_frisbee", "obj_crystal_shard", "stone_heavy", "obj_rubber_duck_flat", "obj_pizza_slice"]
const STYLES := ["current", "silhouette"]

var out_dir := "user://shots"
var main: Node
var frames := 0
var step := 0
var desat: ShaderMaterial


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float amount = 0.6;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV) * COLOR; float g = dot(c.rgb, vec3(0.299,0.587,0.114)); COLOR = vec4(mix(c.rgb, vec3(g), amount), c.a); }"
	desat = ShaderMaterial.new()
	desat.shader = sh
	main = load("res://scenes/main.tscn").instantiate()
	main.set("screen", "menu")
	root.add_child(main)
	current_scene = main


func _style(s: String) -> void:
	var img: TextureRect = main.get("stone_img")
	var lock: Control = main.get("card_lock")
	img.material = null
	img.self_modulate = Color.WHITE
	lock.rotation = 0.12
	match s:
		"current":
			return
		"a":
			# Full shape, slight dim; small padlock up in the card's corner, off the stone
			img.self_modulate = Color(0.78, 0.78, 0.82)
			lock.rotation = 0.0
			lock.size = Vector2(84, 84)
			lock.position = Vector2(600 - 84 - 46, 34)
		"silhouette":
			# The old look: dark silhouette with a big padlock over the stone
			img.self_modulate = Color(0.17, 0.13, 0.22, 0.92)
			lock.size = Vector2(130, 130)
			lock.position = Vector2(300 + 70, 120)
		"c":
			# Half-faded colour (light desaturation + dim); padlock where it is today, a bit smaller
			img.self_modulate = Color(0.85, 0.85, 0.88)
			img.material = desat
			lock.size = Vector2(110, 110)
			lock.position = Vector2(300 + 70, 100)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 5:
		main.set("save_disabled", true)
		main.call("_show_screen", "menu")
	elif frames == 50:
		if main.get("missions_root").visible:
			main.get("missions_root").closed.emit()
	elif frames >= 80:
		var phase := (frames - 80) % 40
		var total := STONES.size() * STYLES.size()
		if phase == 0:
			if step >= total:
				return true
			var list: Array = load("res://scripts/throwables.gd").all()
			for i in list.size():
				if String(list[i]["id"]) == STONES[step / STYLES.size()]:
					main.set("throwable_index", i)
			main.call("_change_throwable", 0)
		elif phase == 30:
			_style(STYLES[step % STYLES.size()])
		elif phase == 35:
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out_dir, STYLES[step % STYLES.size()], STONES[step / STYLES.size()]])
			step += 1
	return false
