shader_type canvas_item;
render_mode unshaded;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float clouds(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(cell), hash2(cell + vec2(1, 0)), f.x),
		mix(hash2(cell + vec2(0, 1)), hash2(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * vec2(4.1, 8.4) + vec2(-TIME * 0.051, 1.0);
	float cloud = clouds(p) * 0.66 + clouds(p * 2.05 + vec2(7.0, TIME * 0.025)) * 0.34;
	float border = smoothstep(0.12, 0.76, length((UV - 0.5) * vec2(1.29, 0.88)));
	float haze = smoothstep(0.28, 0.84, cloud) * (0.043 + border * 0.13);
	float vignette = smoothstep(0.30, 0.78, length((UV - 0.5) * vec2(1.04, 0.90))) * 0.27;
	vec3 tint = mix(vec3(0.52, 0.54, 0.66), vec3(0.025, 0.024, 0.059), vignette / max(haze + vignette, 0.01));
	COLOR = vec4(tint, haze + vignette);
}
