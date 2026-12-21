shader_type spatial;
render_mode diffuse_lambert;

varying vec3 world;
varying vec3 facet;
uniform bool wet_lake = false;
uniform vec3 ink_origin = vec3(0.0, 1.69, -4.1);
uniform float ink_strength = 1.0;
uniform vec3 moon_direction;
uniform float moon_glint = 0.0;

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
		float film = 1.0 - smoothstep(.01, .59, world.y - sediment * .11);
		float grain = sin(world.x * 17.0 + world.z * 13.0) * sin(world.z * 19.0 - world.y * 17.0);
		vec3 seams = vec3(grain, sin(world.y * 21.0 + world.z * 13.0), -grain);
		vec3 perturb = (VIEW_MATRIX * vec4(seams, 0.0)).xyz;
		NORMAL = normalize(NORMAL + (perturb - NORMAL * dot(perturb, NORMAL)) * (.13 + grain * .04));
		float lichens = smoothstep(.48, .82, sediment * .64 + fragment_noise * .36) * wet;
		vec3 slate = facet * vec3(.50, .59, .74) * (.76 + sediment * .20 + fragment_noise * .17);
		slate = mix(slate, vec3(.082, .124, .091) * (.71 + fragment_noise * .48), lichens * .47);
		ALBEDO = slate * (1.0 - film * .18) * (.91 + grain * .085);
		ROUGHNESS = clamp(.78 - film * .39 + grain * .094 + lichens * .14, .37, .88);
		SPECULAR = (.23 + film * .21) * (1.0 - lichens * .54);
		float shore_shade = smoothstep(7.3,15.7,-world.z);
		float moss_bank = smoothstep(.08,.55,wet)*smoothstep(.31,.77,sediment*.5+fragment_noise*.5);
		ALBEDO = mix(ALBEDO,vec3(.084,.137,.092),moss_bank*.65)*(1.-shore_shade*.43);
		SPECULAR *= 1.-.77*shore_shade;
		float spill = exp(-distance(world, ink_origin) * .44) * ink_strength;
		EMISSION += spill * vec3(.106, .012, .089);
		vec3 moon = normalize((VIEW_MATRIX * vec4(moon_direction, 0.0)).xyz);
		vec3 half_vector = normalize(moon + VIEW);
		float silver = pow(max(dot(NORMAL, half_vector), 0.0), mix(30.0, 9.0, film));
		float above_water = smoothstep(.025, .24, world.y);
		float broken_film = .31 + .69 * smoothstep(.39, .87, fragment_noise * .47 + film * .53);
		EMISSION += vec3(.24, .33, .53) * silver * above_water * broken_film * (1.0 - lichens * .57) * moon_glint * (1.-.81*shore_shade);
	}
}
