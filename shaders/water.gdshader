shader_type canvas_item;
// Side view of the liquid body. The theme's liquid texture (art/backgrounds/bg_<theme>_liquid.png)
// is tiled over the theme's base color; waves, glints, glow and the foam line are animated here.

uniform vec4 base_color : source_color = vec4(0.38, 0.65, 0.68, 1.0);
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.33, 0.0, 1.0);
uniform sampler2D liquid_tex : source_color, repeat_enable, filter_linear;
uniform bool use_tex = false;
uniform vec2 tex_world_size = vec2(720.0, 466.0);
uniform vec2 rect_size = vec2(120000.0, 1400.0);
uniform float surface_offset = 6.0;
uniform float wave_amp = 1.0;
uniform float glow = 0.0;
// Fades the whole liquid in when the background changes
uniform float opacity = 1.0;

void fragment() {
	vec2 p = UV * rect_size;
	float wave = (sin(p.x * 0.018 + TIME * 1.6) * 2.6 + sin(p.x * 0.047 - TIME * 2.3) * 1.3) * wave_amp;
	float surf = p.y - (surface_offset + wave);
	if (surf < 0.0) {
		discard;
	}
	vec3 col = base_color.rgb;
	if (use_tex) {
		vec2 tuv = (p + vec2(TIME * 10.0, sin(TIME * 0.6) * 5.0)) / tex_world_size;
		vec4 t = texture(liquid_tex, tuv);
		col = mix(col, t.rgb, t.a);
	}
	// Darker with depth
	col *= mix(1.0, 0.72, smoothstep(0.0, 700.0, p.y));

	// Light band right under the surface
	col += vec3(0.07) * (1.0 - smoothstep(0.0, 40.0, surf));

	// Moving glints
	float band = sin(p.y * 0.32 - TIME * 0.6 + sin(p.x * 0.009 + TIME * 0.3) * 2.5);
	float streak = sin(p.x * 0.027 + p.y * 0.015 + TIME * 1.1) * sin(p.x * 0.0105 - TIME * 0.55);
	float glint = smoothstep(0.94, 1.0, band) * smoothstep(0.3, 0.9, streak) * (1.0 - smoothstep(0.0, 400.0, p.y));
	col = mix(col, foam_color.rgb, glint * 0.35);

	// Glowing liquids
	if (glow > 0.0) {
		float blob = sin(p.x * 0.011 + TIME * 0.9) * sin(p.y * 0.02 - TIME * 0.6 + p.x * 0.004);
		col += glow_color.rgb * glow * (0.15 + 0.3 * smoothstep(0.2, 1.0, blob));
	}

	// Outlined foam line on top, matching the art's thick outlines
	float foam = 1.0 - smoothstep(2.5, 4.0, surf);
	float outline = smoothstep(4.0, 5.0, surf) * (1.0 - smoothstep(6.0, 7.0, surf));
	col = mix(col, foam_color.rgb, foam);
	col = mix(col, base_color.rgb * 0.55, outline * 0.6);

	COLOR = vec4(col, opacity);
}
