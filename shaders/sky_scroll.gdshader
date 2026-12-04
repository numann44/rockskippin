shader_type canvas_item;
// Shifts the sky sideways (it is seamless left-right), driven by main.gd from the camera
uniform float offset = 0.0;

void fragment() {
	COLOR = texture(TEXTURE, vec2(fract(UV.x + offset), UV.y));
}
