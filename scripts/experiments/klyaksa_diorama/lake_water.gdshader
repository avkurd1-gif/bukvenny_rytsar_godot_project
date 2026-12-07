shader_type spatial;
render_mode unshaded, cull_disabled;

varying vec2 basin;
uniform float ink_presence = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(52.31, 143.17))) * 43758.5453);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), f.x), f.y);
}

void vertex() {
	basin = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = floor(basin * 29.0) / 29.0;
	float grain = noise_at(p * vec2(6.4, 9.4));
	float depth = noise_at(p * vec2(.64, .82));
	float chop = noise_at(p * vec2(2.9, 13.0) + vec2(TIME * .36, -TIME * 1.38));
	float fine = noise_at(p * vec2(8.0, 26.0) - vec2(TIME * .21, TIME * .47));
	float ripple = smoothstep(.52, .79, chop) * (.50 + .50 * fine);

	vec3 color = mix(vec3(.044, .059, .100), vec3(.12, .17, .26), depth * .72 + grain * .28);
	color += vec3(.071, .11, .17) * ripple;
	float silt = smoothstep(3.5, 7.8, p.y + noise_at(p * .62) * 1.3);
	color = mix(color, color * vec3(1.20, 1.16, .98) + grain * vec3(.031, .038, .032), silt);

	float shimmer = abs(p.x + 6.35 - p.y * .24 + (chop - .5) * 2.1 + sin(p.y * .61 + TIME * .54) * .27);
	float reflected = exp(-shimmer * (.75 + max(-p.y, 0.0) * .028))
		* smoothstep(.37, .85, ripple + fine * .22) * (1.0 - silt * .76);
	color += reflected * vec3(.43, .53, .77);
	float violet = exp(-length((p - vec2(0.0, -4.1)) * vec2(.27, .78)));
	color += violet * (smoothstep(.46, .76, chop) * .62 + .14) * vec3(.21, .045, .28) * ink_presence;
	ALBEDO = color;
}
