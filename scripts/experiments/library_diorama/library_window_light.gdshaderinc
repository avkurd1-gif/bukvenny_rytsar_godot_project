uniform vec2 window_origin;
uniform vec3 moon_ray;
uniform float moonlight = 1.0;

float window_aperture(vec2 point, float softness) {
	float across = abs(point.x);
	float arch = 4.91 + 2.06 * (1.0 - pow(clamp(across / 1.94, 0.0, 1.0), 1.36));
	float opening = (1.0 - smoothstep(1.94 - softness, 1.94 + softness, across)) *
		smoothstep(1.24 - softness, 1.24 + softness, point.y) *
		(1.0 - smoothstep(arch - softness, arch + softness, point.y));
	float mullion = smoothstep(.022, .095 + softness * .36, across);
	float crossbar = smoothstep(.025, .095 + softness * .36, abs(point.y - 3.62));
	float slat_x = smoothstep(-1.51, -1.32, point.x) * (1.0 - smoothstep(.89, 1.13, point.x));
	float slat = 1.0 - slat_x * (1.0 - smoothstep(.065, .18, abs(point.y - (2.25 - .068 * point.x))));
	return opening * mix(.21, 1.0, mullion * crossbar * slat);
}

float window_moonlight(vec3 world) {
	float depth = world.z - window_origin.y;
	if (depth <= .01 || moonlight <= .001) {
		return 0.0;
	}
	vec2 entry = world.xy - moon_ray.xy * depth;
	float softness = mix(.13, .52, smoothstep(1.5, 15.0, depth));
	float left = window_aperture(entry + vec2(window_origin.x, 0.0), softness);
	float right = window_aperture(entry - vec2(window_origin.x, 0.0), softness);
	float falloff = mix(1.0, .60, smoothstep(2.0, 18.0, depth));
	return (left + .70 * right) * moonlight * falloff;
}
