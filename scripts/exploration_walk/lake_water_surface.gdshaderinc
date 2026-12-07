float lake_hash(vec2 p) {
	return fract(sin(dot(p, vec2(52.31, 143.17))) * 43758.5453);
}

float lake_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(lake_hash(i), lake_hash(i + vec2(1, 0)), f.x),
		mix(lake_hash(i + vec2(0, 1)), lake_hash(i + vec2(1)), f.x), f.y);
}

void lake_wave(vec2 p, out float chop, out float fine, out float ripple) {
	chop = lake_noise(p * vec2(2.9, 13.0) + vec2(TIME * .36, -TIME * 1.38));
	fine = lake_noise(p * vec2(8.0, 26.0) - vec2(TIME * .21, TIME * .47));
	ripple = smoothstep(.52, .79, chop) * (.50 + .50 * fine);

}

vec3 lake_water_color(float depth, float grain, float ripple) {
	vec3 color = mix(vec3(.044, .059, .100), vec3(.12, .17, .26), depth * .72 + grain * .28);
	return color + vec3(.071, .11, .17) * ripple;
}
