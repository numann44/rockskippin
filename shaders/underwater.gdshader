shader_type canvas_item;
// The thrown object's own material.
// - While it sinks: the part under the water line is tinted with the liquid and fades with depth,
//   so it looks like it goes into the liquid instead of vanishing behind it.
// - What the map's liquid did to it (scripts/biomes.gd): a coat texture (heat cracks, frost, drips)
//   masked to its silhouette, a tint (red-hot, charred) and an optional hot glow pulse.

uniform bool active = false;
uniform float water_y = 0.0;
uniform vec4 water_color : source_color = vec4(0.3, 0.6, 0.7, 1.0);
// Depth (pixels) at which the object is gone
uniform float fade_depth = 150.0;

uniform sampler2D coat_tex : source_color, repeat_enable, filter_linear;
uniform bool use_coat = false;
uniform float coat_amount = 0.0;
// Coat pattern size in the object's local pixels
uniform float coat_scale = 110.0;
uniform vec4 tint_color : source_color = vec4(1.0, 0.6, 0.4, 1.0);
uniform float tint_amount = 0.0;
// 0 = none; above 0 the coat and tint glow and pulse like something hot
uniform float glow = 0.0;

// Pack 31: the map's liquid clinging to the throwable's lower edge while it skips (wet_<map>_rim).
// The strip's bottom row is the edge; it is laid inside the silhouette along whatever side faces
// down in the world, so it stays underneath while the picture spins.
uniform sampler2D rim_tex : source_color, repeat_enable, filter_linear;
uniform bool use_rim = false;
uniform float rim_amount = 0.0;
// World px the strip's height covers (its 96 px at the throwable's art scale)
uniform float rim_px = 24.0;
// World px of the throwable's own dark outline, kept clear so the rim sits just inside it
uniform float rim_inset = 1.5;

// Pack 31: the map's liquid taking the throwable over while it sinks (sink_<map>_cover)
uniform sampler2D cover_tex : source_color, repeat_enable, filter_linear;
uniform bool use_cover = false;
// 0..1: how far the takeover has spread
uniform float cover_amount = 0.0;
uniform float cover_max = 0.8;
// 0 = from below, 1 = from the edges inward, 2 = sweeping left to right, 3 = everywhere at once
uniform int cover_mode = 0;
// World px of one tile of the texture, and the throwable's drawn radius
uniform float cover_scale = 128.0;
uniform float body_r = 50.0;

varying float world_y;
varying vec2 local_p;
varying vec2 world_p;
varying vec2 origin_p;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	world_y = world_p.y;
	origin_p = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	local_p = VERTEX;
}

void fragment() {
	// COLOR already holds the texture times the modulate
	vec4 c = COLOR;
	if (tint_amount > 0.0) {
		c.rgb = mix(c.rgb, c.rgb * 0.35 + tint_color.rgb * 0.65, tint_amount);
	}
	if (use_coat && coat_amount > 0.0) {
		vec4 t = texture(coat_tex, local_p / coat_scale + vec2(0.37, 0.11));
		float pulse = 1.0 + glow * 0.25 * sin(TIME * 5.0 + local_p.x * 0.05);
		c.rgb = mix(c.rgb, t.rgb * pulse, t.a * coat_amount);
	}
	if (use_rim && rim_amount > 0.0 && c.a > 0.5) {
		// Which way is world-down in the picture: picture UV per world px, from screen derivatives
		mat2 w = mat2(dFdx(world_p), dFdy(world_p));
		mat2 u = mat2(dFdx(UV), dFdy(UV));
		float det = w[0][0] * w[1][1] - w[1][0] * w[0][1];
		if (abs(det) > 1e-6) {
			vec2 uv_down = (u * inverse(w)) * vec2(0.0, 1.0);
			// Distance (world px) to the silhouette's edge straight below this pixel
			float dist = -1.0;
			float stp = (rim_px + rim_inset) / 12.0;
			for (int i = 1; i <= 12; i++) {
				if (texture(TEXTURE, UV + uv_down * stp * float(i)).a < 0.5) {
					dist = stp * (float(i) - 0.5);
					break;
				}
			}
			if (dist >= rim_inset) {
				vec2 rp = vec2((world_p.x - origin_p.x) / (rim_px * 512.0 / 96.0), 1.0 - (dist - rim_inset) / rim_px);
				vec4 r = texture(rim_tex, vec2(rp.x, clamp(rp.y, 0.0, 0.995)));
				c.rgb = mix(c.rgb, r.rgb, r.a * rim_amount);
			}
		}
	}
	if (use_cover && cover_amount > 0.0) {
		vec2 lp = world_p - origin_p;
		vec4 t = texture(cover_tex, lp / cover_scale);
		// f: 0 where the liquid reaches first, 1 where it reaches last
		float f = 0.5;
		if (cover_mode == 0) {
			f = 0.5 - 0.5 * clamp(lp.y / body_r, -1.0, 1.0);
		} else if (cover_mode == 1) {
			f = 1.0 - clamp(length(lp) / body_r, 0.0, 1.0);
		} else if (cover_mode == 2) {
			f = 0.5 + 0.5 * clamp(lp.x / body_r, -1.0, 1.0);
		}
		// A soft, uneven front: the texture's own shapes lead it
		float front = cover_amount * 1.3 - 0.15;
		float reveal = 1.0 - smoothstep(front - 0.18, front, f + (0.5 - t.a) * 0.12);
		c.rgb = mix(c.rgb, t.rgb, t.a * reveal * cover_max);
	}
	if (glow > 0.0 && tint_amount > 0.0) {
		c.rgb += tint_color.rgb * glow * tint_amount * (0.12 + 0.08 * sin(TIME * 4.0));
	}
	if (active) {
		float d = world_y - water_y;
		// soft edge at the surface
		float under = smoothstep(-1.5, 2.5, d);
		float k = clamp(d / fade_depth, 0.0, 1.0);
		vec3 tinted = mix(c.rgb, water_color.rgb, 0.35 + 0.45 * k);
		c.rgb = mix(c.rgb, tinted, under);
		c.a *= mix(1.0, 0.85 * (1.0 - k), under);
	}
	COLOR = c;
}
