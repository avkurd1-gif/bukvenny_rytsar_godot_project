shader_type canvas_item;
render_mode unshaded;

varying vec2 ground_position;

void vertex() {
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash_at(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ground_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(
		mix(hash_at(cell), hash_at(cell + vec2(1, 0)), f.x),
		mix(hash_at(cell + vec2(0, 1)), hash_at(cell + vec2(1, 1)), f.x), f.y
	);
}

void fragment() {
	float broad = ground_noise(ground_position * 0.017);
	float erosion = ground_noise(ground_position * vec2(0.065, 0.12));
	float grain = ground_noise(ground_position * 0.52);
	float shade = 0.59 + broad * 0.27 + erosion * 0.19 + grain * 0.09;
	COLOR = vec4(COLOR.rgb * shade, COLOR.a);
}
