shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec4 ink_color : source_color = vec4(.78, .031, .105, 1.0);
uniform float intensity = .8;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float pulse = .66 + .19 * sin(world.x * 1.55 + world.z * 1.09 - TIME * 1.17);
	pulse += .12 * sin(TIME * 2.41 + world.y * 3.2);
	ALBEDO = ink_color.rgb * pulse * intensity;
	ALPHA = COLOR.a * .80 * smoothstep(0.0, .30, pulse);
}
