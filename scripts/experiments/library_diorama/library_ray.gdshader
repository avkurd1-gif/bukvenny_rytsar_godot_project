shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float strength = 1.0;

void fragment() {
	float edge = 1.0 - smoothstep(.08,.51,abs(UV.x-.50));
	float haze = .65 + .20 * sin(UV.y * 11.0 + UV.x * 12.0 + TIME * .28) + .12 * cos(UV.x * 51.0);
	float length_mask = smoothstep(0.0,.13,UV.y) * (1.0 - smoothstep(.41,1.0,UV.y));
	ALBEDO = vec3(.19,.34,.78);
	ALPHA = edge * length_mask * haze * .47 * strength;
}
