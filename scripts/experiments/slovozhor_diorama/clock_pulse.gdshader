shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float progress : hint_range(0.0, 1.0) = 0.0;

float bell(float x) {
	return exp(-x * x);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float t = progress;
	// White heart inside the jewel, surrounded by a soft crimson corona.
	float ignite = smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.20, 0.62, t));
	float core = bell(r / 0.115);
	float aura = bell(r / 0.375);
	vec3 light = ignite * (vec3(1.0, 0.075, 0.14) * aura + vec3(1.0, 1.15, 0.99) * core);
	float rays = bell(p.x / 0.021) + bell(p.y / 0.016);
	light += ignite * vec3(1.0, 0.56, 0.28) * rays * bell(r / 0.46) * 0.61;

	// Match the raised bronze bezel at 270 / 320 of the face radius.
	float travel = smoothstep(0.11, 0.74, t);
	float radius = mix(0.08, 0.846, travel);
	float front = r - radius;
	float wave = smoothstep(0.12, 0.26, t) * (1.0 - smoothstep(0.55, 0.83, t));
	light += wave * (vec3(0.90, 0.095, 0.15) * bell(front / 0.135)
		+ vec3(0.83, 0.55, 0.29) * bell(front / 0.028));
	float rim = smoothstep(0.50, 0.69, t) * (1.0 - smoothstep(0.71, 1.0, t));
	float radial = r - 0.842;
	light += rim * (vec3(0.95, 0.21, 0.055) * bell(radial / 0.106)
		+ vec3(1.0, 0.81, 0.45) * bell(radial / 0.029));
	COLOR = vec4(light, 1.0 - smoothstep(0.915, 1.0, r));
}
