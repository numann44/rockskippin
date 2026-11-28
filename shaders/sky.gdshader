shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.49, 0.78, 0.89, 1.0);
uniform vec4 horizon_color : source_color = vec4(1.0, 0.89, 0.70, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.96, 0.84, 1.0);
uniform vec2 sun_pos = vec2(0.74, 0.40);
uniform float sun_size = 0.055;
uniform float aspect = 1.777;

void fragment() {
	vec3 col = mix(top_color.rgb, horizon_color.rgb, smoothstep(0.0, 0.8, UV.y));
	vec2 d = (UV - sun_pos) * vec2(aspect, 1.0);
	float r = length(d);
	float disk = 1.0 - smoothstep(sun_size, sun_size + 0.004, r);
	float glow = exp(-r * 5.0) * 0.55;
	float pulse = 0.9 + 0.1 * sin(TIME * 0.8);
	col += sun_color.rgb * glow * pulse;
	col = mix(col, sun_color.rgb, disk);
	COLOR = vec4(col, 1.0);
}
