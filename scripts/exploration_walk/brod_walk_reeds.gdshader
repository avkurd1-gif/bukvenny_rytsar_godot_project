shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 lantern_position;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wind = sin(TIME * 2.1 - world.z * .73) * .08 + sin(TIME * .87 + world.x * 1.4) * .11;
	VERTEX.xz += vec2(wind * -.27, wind + .055) * UV.y * UV.y;
}

void fragment() {
	float warm = exp(-length(world - lantern_position) * .51);
	ALBEDO = COLOR.rgb * vec3(.67, .81, .84) + vec3(.32, .16, .05) * warm * UV.y;
}
