extends RefCounted
## Particle bursts for the throwables' own effects (crumbs, hearts, notes, glints...).
## A sheet is a 512x128 strip of 4 cells (art pack 8); each particle picks a random cell.
## Without the sheet a tinted fallback shape (a dot or a sparkle) is used.

## Sheets drawn pure white in the art pack, tinted in code
const WHITE_SHEETS := ["fx_frisbee_air", "fx_pebble_drops", "fx_classic_drops", "fx_sink_bubbles"]

const CELLS := 4


static func burst(parent: Node, at: Vector2, sheet: Texture2D, fallback: Texture2D, color: Color,
		amount: int, mode: String, tint_sheet := false, size_k := 1.0) -> void:
	if parent == null or amount <= 0 or (sheet == null and fallback == null):
		return
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.z_index = 5
	p.amount = amount
	if sheet:
		p.texture = sheet
		var mat := CanvasItemMaterial.new()
		mat.particles_animation = true
		mat.particles_anim_h_frames = CELLS
		mat.particles_anim_v_frames = 1
		mat.particles_anim_loop = false
		p.material = mat
		p.anim_offset_min = 0.0
		p.anim_offset_max = 1.0
		p.anim_speed_min = 0.0
		p.anim_speed_max = 0.0
		# Art cells are 128 px: about 26-42 px on screen
		p.scale_amount_min = 0.2
		p.scale_amount_max = 0.33
		# White sheets (droplets, air, bubbles) are tinted; colored ones are drawn as they are
		p.color = color if tint_sheet else Color.WHITE
	else:
		p.texture = fallback
		p.scale_amount_min = 0.12
		p.scale_amount_max = 0.26
		p.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_offset(1, 1.0)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.7, Color(1, 1, 1, 1))
	p.color_ramp = fade
	p.angular_velocity_min = -240.0
	p.angular_velocity_max = 240.0
	match mode:
		"skip":
			p.lifetime = 0.65
			p.direction = Vector2(0.35, -1.0)
			p.spread = 55.0
			p.initial_velocity_min = 150.0
			p.initial_velocity_max = 320.0
			p.gravity = Vector2(0, 1100)
		"perfect":
			p.lifetime = 0.9
			p.position = at + Vector2(0, -18)
			p.direction = Vector2(0, -1.0)
			p.spread = 75.0
			p.initial_velocity_min = 170.0
			p.initial_velocity_max = 360.0
			p.gravity = Vector2(0, 420)
			p.scale_amount_min *= 1.15
			p.scale_amount_max *= 1.2
		"float":
			# Hearts, notes: drift up gently
			p.lifetime = 1.1
			p.position = at + Vector2(0, -24)
			p.direction = Vector2(0.2, -1.0)
			p.spread = 50.0
			p.initial_velocity_min = 90.0
			p.initial_velocity_max = 190.0
			p.gravity = Vector2(0, -60)
			p.angular_velocity_min = -60.0
			p.angular_velocity_max = 60.0
		"air":
			# A single piece left behind in the air
			p.lifetime = 0.55
			p.explosiveness = 1.0
			p.direction = Vector2(-1.0, -0.2)
			p.spread = 25.0
			p.initial_velocity_min = 30.0
			p.initial_velocity_max = 70.0
			p.gravity = Vector2.ZERO
		"bubbles":
			p.lifetime = 1.0
			p.explosiveness = 0.5
			p.direction = Vector2(0, -1.0)
			p.spread = 30.0
			p.initial_velocity_min = 40.0
			p.initial_velocity_max = 110.0
			p.gravity = Vector2(0, -140)
			p.scale_amount_min *= 0.55
			p.scale_amount_max *= 0.6
			p.angular_velocity_min = 0.0
			p.angular_velocity_max = 0.0
		"surface":
			# Bits left floating on the water (crumbs, butter, a pepperoni)
			p.lifetime = 1.2
			p.direction = Vector2(1.0, -0.6)
			p.spread = 180.0
			p.initial_velocity_min = 40.0
			p.initial_velocity_max = 110.0
			p.gravity = Vector2(0, 160)
			p.damping_min = 60.0
			p.damping_max = 90.0
	p.scale_amount_min *= size_k
	p.scale_amount_max *= size_k
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(p.lifetime + 0.6).timeout.connect(p.queue_free)
