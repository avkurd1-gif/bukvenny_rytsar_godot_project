shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 lantern_position;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pixel = floor(UV * vec2(7.0, 9.0)) - vec2(3.0, 4.0);
	float spine = floor(pixel.y * .42);
	if (abs(pixel.x + spine) + abs(pixel.y) * .69 > 3.15) { discard; }
	float edge = step(pixel.x + spine, .0);
	float light = exp(-length(world - lantern_position) * .32);
	vec3 cool = COLOR.rgb * mix(vec3(.57, .68, .73), vec3(.85, .85, .79), edge);
	ALBEDO = cool + vec3(.31, .15, .045) * light;
}
