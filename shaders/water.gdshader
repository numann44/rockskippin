shader_type canvas_item;
// Side view of the liquid. Colors, waves and glow come from the level theme.
// If a liquid texture is set (art/bg_<theme>_liquid.png) it replaces the flat colors.

uniform vec4 shallow_color : source_color = vec4(0.36, 0.76, 0.82, 1.0);
uniform vec4 deep_color : source_color = vec4(0.11, 0.31, 0.43, 1.0);
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.33, 0.0, 1.0);
uniform sampler2D liquid_tex : source_color, repeat_enable, filter_linear;
uniform bool use_tex = false;
uniform vec2 tex_world_size = vec2(720.0, 466.0);
uniform vec2 rect_size = vec2(120000.0, 1400.0);
uniform float surface_offset = 6.0;
uniform float depth_fade = 520.0;
uniform float opacity = 0.93;
uniform float wave_amp = 1.0;
uniform float glow = 0.0;

void fragment() {
	vec2 p = UV * rect_size;
	float wave = (sin(p.x * 0.018 + TIME * 1.6) * 3.0 + sin(p.x * 0.047 - TIME * 2.3) * 1.6) * wave_amp;
	float surf = p.y - (surface_offset + wave);
	if (surf < 0.0) {
		discard;
	}
	float d = clamp(p.y / depth_fade, 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.0, 1.0, d));
	if (use_tex) {
		vec2 tuv = (p + vec2(TIME * 8.0, sin(TIME * 0.7) * 4.0)) / tex_world_size;
		col = texture(liquid_tex, tuv).rgb * mix(1.0, 0.6, d);
	}

	// Soft light band right under the surface
	col += vec3(0.10, 0.12, 0.10) * (1.0 - smoothstep(0.0, 60.0, surf));

	// Moving horizontal glints
	float band = sin(p.y * 0.32 - TIME * 0.6 + sin(p.x * 0.009 + TIME * 0.3) * 2.5);
	float streak = sin(p.x * 0.027 + p.y * 0.015 + TIME * 1.1) * sin(p.x * 0.0105 - TIME * 0.55);
	float glint = smoothstep(0.93, 1.0, band) * smoothstep(0.25, 0.9, streak) * (1.0 - d);
	col += glint * 0.45;

	// Glowing liquids (lava, cosmic goo)
	if (glow > 0.0) {
		float blob = sin(p.x * 0.011 + TIME * 0.9) * sin(p.y * 0.02 - TIME * 0.6 + p.x * 0.004);
		col += glow_color.rgb * glow * (0.25 + 0.35 * smoothstep(0.2, 1.0, blob)) * (1.0 - d * 0.5);
	}

	// Foam line on the very top
	float foam = 1.0 - smoothstep(0.0, 3.5, surf);
	col = mix(col, foam_color.rgb, foam * 0.9);

	COLOR = vec4(col, mix(1.0, opacity, smoothstep(0.0, 8.0, surf)));
}
