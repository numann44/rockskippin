shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.49, 0.78, 0.89, 1.0);
uniform vec4 horizon_color : source_color = vec4(1.0, 0.89, 0.70, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.96, 0.84, 1.0);
uniform vec2 sun_pos = vec2(0.72, 0.30);
uniform float sun_size = 0.07;
uniform float aspect = 0.5625;
uniform float star_density = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 col = mix(top_color.rgb, horizon_color.rgb, smoothstep(0.0, 0.65, UV.y));

	if (star_density > 0.0) {
		vec2 grid = UV * vec2(aspect, 1.0) * 70.0;
		vec2 cell = floor(grid);
		float h = hash(cell);
		vec2 local = fract(grid) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.6;
		float dot_mask = 1.0 - smoothstep(0.04, 0.09, length(local));
		float lit = step(1.0 - 0.12 * star_density, h);
		float twinkle = 0.55 + 0.45 * sin(TIME * 2.0 + h * 60.0);
		col += vec3(dot_mask * lit * twinkle) * (1.0 - smoothstep(0.1, 0.6, UV.y));
	}

	vec2 d = (UV - sun_pos) * vec2(aspect, 1.0);
	float r = length(d);
	float disk = 1.0 - smoothstep(sun_size, sun_size + 0.004, r);
	float glow = exp(-r * 5.0) * 0.55;
	float pulse = 0.9 + 0.1 * sin(TIME * 0.8);
	col += sun_color.rgb * glow * pulse;
	col = mix(col, sun_color.rgb, disk);
	COLOR = vec4(col, 1.0);
}
