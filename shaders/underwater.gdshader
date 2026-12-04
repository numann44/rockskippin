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

varying float world_y;
varying vec2 local_p;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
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
