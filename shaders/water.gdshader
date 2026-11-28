shader_type canvas_item;

uniform vec4 shallow_color : source_color = vec4(0.36, 0.76, 0.82, 1.0);
uniform vec4 deep_color : source_color = vec4(0.11, 0.31, 0.43, 1.0);
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec2 rect_size = vec2(120000.0, 900.0);
uniform float surface_offset = 6.0;
uniform float depth_fade = 380.0;
uniform float opacity = 0.93;

void fragment() {
	vec2 p = UV * rect_size;
	float wave = sin(p.x * 0.018 + TIME * 1.6) * 3.0 + sin(p.x * 0.047 - TIME * 2.3) * 1.6;
	float surf = p.y - (surface_offset + wave);
	if (surf < 0.0) {
		discard;
	}
	float d = clamp(p.y / depth_fade, 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.0, 1.0, d));

	// soft light band right under the surface
	col += vec3(0.10, 0.12, 0.10) * (1.0 - smoothstep(0.0, 60.0, surf));

	// moving horizontal glints
	float band = sin(p.y * 0.32 - TIME * 0.6 + sin(p.x * 0.009 + TIME * 0.3) * 2.5);
	float streak = sin(p.x * 0.027 + p.y * 0.015 + TIME * 1.1) * sin(p.x * 0.0105 - TIME * 0.55);
	float glint = smoothstep(0.93, 1.0, band) * smoothstep(0.25, 0.9, streak) * (1.0 - d);
	col += glint * 0.45;

	// foam line on the very top
	float foam = 1.0 - smoothstep(0.0, 3.5, surf);
	col = mix(col, foam_color.rgb, foam * 0.9);

	COLOR = vec4(col, mix(1.0, opacity, smoothstep(0.0, 8.0, surf)));
}
