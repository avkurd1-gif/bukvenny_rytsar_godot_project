shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 offset = (UV - vec2(0.50, 0.48)) * vec2(1.24, 0.99);
	float border = smoothstep(0.29, 0.76, length(offset));
	float foreground = smoothstep(0.74, 1.0, UV.y);
	COLOR = vec4(0.018, 0.029, 0.066, border * 0.38 + foreground * 0.06);
}
