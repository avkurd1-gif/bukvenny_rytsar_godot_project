shader_type spatial;
render_mode diffuse_lambert;

varying vec3 world;
varying vec3 facet;
uniform bool wet_lake = false;
uniform vec3 ink_origin = vec3(0.0, 1.69, -4.1);
uniform float ink_strength = 1.0;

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
	if (wet_lake) {
		float film = 1.0 - smoothstep(.015, .42, world.y - sediment * .09);
		float grain = sin(world.x * 17.0 + world.z * 13.0) * sin(world.z * 19.0 - world.y * 17.0);
		vec3 seams = vec3(grain, sin(world.y * 21.0 + world.z * 13.0), -grain);
		vec3 perturb = (VIEW_MATRIX * vec4(seams, 0.0)).xyz;
		NORMAL = normalize(NORMAL + (perturb - NORMAL * dot(perturb, NORMAL)) * (.10 + grain * .035));
		ALBEDO *= mix(vec3(.82, .88, .97), vec3(.96, .93, .93), wet) * (.88 + grain * .09);
		ROUGHNESS = clamp(.76 - film * .27 + grain * .085, .39, .84);
		SPECULAR = .32 + film * .17;
		float spill = exp(-distance(world, ink_origin) * .44) * ink_strength;
		EMISSION += spill * vec3(.108, .018, .096);
	}
}
