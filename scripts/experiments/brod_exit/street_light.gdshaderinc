vec4 street_corners(vec2 p) {
	float cell_hash = dot(floor(p), vec2(127.1, 311.7));
	return fract(sin(cell_hash + vec4(0.0, 127.1, 311.7, 438.8)) * 43758.54);
}

float street_noise(vec2 p) {
	vec4 corners = street_corners(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(corners.x, corners.y, f.x), mix(corners.z, corners.w, f.x), f.y);
}

vec3 street_relief(vec2 p) {
	vec4 corners = street_corners(p);
	vec2 local = fract(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), local);
	vec2 slope = 6.0 * local * (1.0 - local);
	return vec3(mix(mix(corners.x, corners.y, f.x), mix(corners.z, corners.w, f.x), f.y),
		mix(corners.y - corners.x, corners.w - corners.z, f.y) * slope.x,
		mix(corners.z - corners.x, corners.w - corners.y, f.x) * slope.y);
}

// World-space positions supplied by the facade patches.
uniform vec3 corruption_centers[5];

float corruption_spill(vec3 sample_pos, float radius, int count) {
	float light = 0.0;
	if (radius > .01) {
		for (int i = 0; i < 5; i++) {
			if (i >= count) { break; }
			vec3 d = (sample_pos - corruption_centers[i]) * vec3(1.0, .81, 1.0);
			light += 1.0 - smoothstep(.0081, radius * radius, dot(d, d));
		}
	}
	return min(light, 1.0);
}

// The spill follows the same direction as the lantern's down-street spotlight.
float street_lantern_footprint(vec3 surface, vec3 lamp) {
	vec2 step = surface.xz - lamp.xz;
	vec2 axis = vec2(.435, .900);
	float along = dot(step, axis);
	float across = dot(step, vec2(axis.y, -axis.x));
	vec2 elliptical = vec2(across / 1.64, (along - 2.55) / 3.9);
	float field = dot(elliptical, elliptical);
	return exp(-field * 1.34) * smoothstep(-1.25, .75, along);
}

float deposited_ink(vec3 sample_pos, vec4 stain) {
	if (stain.w < .002) { return 0.0; }
	vec2 d = sample_pos.xz - stain.xz;
	return stain.w * (1.0 - smoothstep(.025, .89, dot(d, d)));
}

// Conservative solid bounds for the houses nearest the shafts.
// The camera-to-sample leg is independently clipped against the scene depth.
float box_shadow(vec3 p, vec3 inverse_direction, vec3 box_center, vec3 half_size) {
	vec3 a = (box_center - half_size - p) * inverse_direction;
	vec3 b = (box_center + half_size - p) * inverse_direction;
	vec3 near_t = min(a, b);
	vec3 far_t = max(a, b);
	float enter = max(0.011, max(near_t.x, max(near_t.y, near_t.z)));
	float exit = min(far_t.x, min(far_t.y, far_t.z));
	return smoothstep(.0, .31, exit - enter);
}

float street_moon_visibility(vec3 p, vec3 toward_light) {
	p /= 1.30;
	vec3 inverse_direction = 1.0 / (toward_light + vec3(.00001));
	float shadow = box_shadow(p, inverse_direction, vec3(-7.34, 1.78, -14.85), vec3(2.62, 1.78, 1.90));
	shadow = max(shadow, box_shadow(p, inverse_direction, vec3(-7.34, 3.92, -14.85), vec3(2.90, .60, 2.10)));
	shadow = max(shadow, box_shadow(p, inverse_direction, vec3(9.73, 2.15, -15.50), vec3(3.00, 2.15, 3.35)));
	shadow = max(shadow, box_shadow(p, inverse_direction, vec3(9.73, 4.65, -15.50), vec3(1.95, .53, 3.66)));
	return 1.0 - shadow;
}
