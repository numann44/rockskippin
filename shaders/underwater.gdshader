shader_type canvas_item;
// The part of a sinking throwable that is under the water line: tinted with the water and
// fading with depth, so it looks like it goes into the water instead of vanishing behind it.

uniform bool active = false;
uniform float water_y = 0.0;
uniform vec4 water_color : source_color = vec4(0.3, 0.6, 0.7, 1.0);
// Depth (pixels) at which the object is gone
uniform float fade_depth = 150.0;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	// COLOR already holds the texture times the modulate
	vec4 c = COLOR;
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
