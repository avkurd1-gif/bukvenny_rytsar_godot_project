shader_type sky;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + 1.0), f.x), f.y);
}

float clouds(vec2 p) {
	float n = 0.0;
	float power = .50;
	for (int i = 0; i < 5; i++) {
		n += power * noise_at(p);
		p = mat2(vec2(1.71, .90), vec2(-.90, 1.71)) * p + 18.0;
		power *= .50;
	}
	return n;
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	float y = max(ray.y, 0.0);
	float angle = atan(ray.x, -ray.z);
	vec2 field = vec2(angle * 10.8, y * 24.7);
	float density = clouds(field + vec2(3.2, 4.1));
	float upper = clouds(field * vec2(.64, 1.40) + vec2(-7.3, 11.6));
	float veil = smoothstep(.28, .71, density * .74 + upper * .26);
	float horizon = exp(-y * 12.2);
	vec3 night = mix(vec3(.084, .113, .178), vec3(.020, .032, .073), smoothstep(.0, .66, y));
	vec3 storm = mix(vec3(.062, .069, .118), vec3(.022, .027, .059), smoothstep(.06, .48, y));
	vec3 glow = vec3(.32, .076, .122) * horizon * (.39 + .61 * smoothstep(.16, .69, upper));

	vec3 moon_direction = normalize(vec3(.409, .062, -1.0));
	float separation = length(ray - moon_direction);
	float disk = 1.0 - smoothstep(.0165, .0185, separation);
	float corona = exp(-separation * 17.4);
	float cloud_silver = smoothstep(.24, .45, density) * (1.0 - smoothstep(.45, .68, density));
	vec2 moon_uv = vec2(ray.x - moon_direction.x, ray.y - moon_direction.y) * 163.0 + vec2(4.0, 9.0);
	float maria = .81 + noise_at(moon_uv) * .19;
	vec3 moon = vec3(.73, .81, .93) * disk * maria * mix(1.0, .68, veil);
	vec3 halo = vec3(.36, .51, .73) * corona * (.51 + cloud_silver * .37);

	vec2 star_grid = vec2(angle * 151.0, asin(clamp(ray.y, -1.0, 1.0)) * 151.0);
	vec2 star_id = floor(star_grid);
	float scatter = hash(star_id + vec2(61.0, .1));
	vec2 center = vec2(hash(star_id + 4.1), hash(star_id - 12.5)) * .56 + .22;
	float star = (1.0 - smoothstep(.021, .073, length(fract(star_grid) - center)))
		* step(.983, scatter) * (1.0 - veil) * smoothstep(.045, .18, y);
	COLOR = mix(night, storm, veil) + glow * (.55 + (1.0 - veil) * .79) + halo + moon;
	COLOR += vec3(.63, .73, .89) * star * .47;
}
