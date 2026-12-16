shader_type spatial;

uniform vec2 fountain_center;
varying vec2 world_surface;

void vertex() {
	world_surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 surface = world_surface - fountain_center;
	float radius = length(surface);
	float main_ripple = .5 + .5 * sin(radius * 71.0 - TIME * 9.5);
	float cross_ripple = .5 + .5 * sin(dot(surface, vec2(41.0, 27.0)) + TIME * 4.0);
	float glint = pow(main_ripple * cross_ripple, 5.0);
	float basin_shade = smoothstep(.08, .95, radius);
	ALBEDO = mix(vec3(.091, .218, .24), vec3(.145, .32, .35), basin_shade)
		+ vec3(.24, .38, .44) * glint;
	ROUGHNESS = .24 + main_ripple * .15;
	SPECULAR = .54;
}
