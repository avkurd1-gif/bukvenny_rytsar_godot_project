shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float strength = 1.0;

void fragment() {
	float h = 1.0 - UV.y;
	float x = UV.x - .5;
	float wisps = 0.0;
	for (int i = 0; i < 4; i++) {
		float phase = float(i) * 1.95;
		float wave = sin(h * 19.0 + phase - TIME * 1.25) * (.025 + .080 * h);
		float branch = (float(i) - 1.5) * h * .118;
		float distance_to_wisp = abs(x - wave - branch);
		wisps += (1.0 - smoothstep(.0015, .020, distance_to_wisp)) *
			(.43 + .23 * sin(h * 26.0 + phase + TIME));
	}
	float core = exp(-abs(x) * 31.0 - h * 6.2) * .50;
	float haze = exp(-abs(x) * (9.0 - h * 2.0)) * (1.0 - h) * .14;
	ALBEDO = mix(vec3(.39,.075,.94), vec3(.79,.34,1.0), core);
	ALPHA = (core + haze + wisps * .35) * (1.0 - smoothstep(.35,1.0,h)) * strength;
}
