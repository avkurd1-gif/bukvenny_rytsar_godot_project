shader_type spatial;
render_mode diffuse_lambert;

varying vec3 world;
varying vec3 facet;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facet = COLOR.rgb;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(face, NORMAL) < 0.0 ? -face : face;
	vec3 p = floor(world * 22.0);
	float fragment_noise = fract(sin(dot(p, vec3(41.29, 13.06, 76.21))) * 43758.54);
	float sediment = sin(world.y * 21.0 + world.x * 3.4 + world.z * .6) * .5 + .5;
	float wet = smoothstep(.01, .41, world.y);
	vec3 moss = vec3(.11, .17, .12) * wet * smoothstep(.46, .78, fragment_noise * .52 + sediment * .48);
	ALBEDO = facet * (.68 + fragment_noise * .25 + sediment * .19) * mix(.61, 1.0, wet) + moss;
	ROUGHNESS = mix(.21, .79, wet);
}
