shader_type canvas_item;
render_mode unshaded;

float ridge(vec2 p) {
	return sin(p.x + sin(p.y * 1.1) * 0.9) * cos(p.y + p.x * 0.22);
}

void fragment() {
	vec2 p = UV * vec2(7.6, 11.0);
	float mist = smoothstep(0.03, 0.86, ridge(p + vec2(TIME * 0.11, 0.0)));
	mist *= 0.45 + 0.55 * ridge(p * 0.55 + vec2(-TIME * 0.08, 0.7));
	float edge = smoothstep(0.27, 0.72, length((UV - 0.5) * vec2(1.17, 0.92)));
	COLOR = vec4(mix(vec3(0.57, 0.67, 0.70), vec3(0.015, 0.026, 0.044), edge),
		0.045 + mist * 0.12 + edge * 0.42);
}
