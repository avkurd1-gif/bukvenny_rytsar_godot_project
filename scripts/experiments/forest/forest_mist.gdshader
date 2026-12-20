shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 vapor : source_color = vec3(.33, .47, .54);

void fragment() {
	float edge = pow(max(0.0, sin(UV.x * PI) * sin(UV.y * PI)), 1.5);
	float drift = sin(UV.x * 13.0 + UV.y * 8.0 - TIME * .24);
	float wisps = sin(UV.x * 21.0 + UV.y * 15.0 + TIME * .18 + drift * 1.8);
	ALBEDO = vapor;
	ALPHA = edge * (.078 + drift * .038 + wisps * .022);
}
