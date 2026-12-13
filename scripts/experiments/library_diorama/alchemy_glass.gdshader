shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform float intensity = 1.0;

void fragment() {
	float fresnel = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 2.5);
	float w = UV.x * 6.283185307;
	float reflection = pow(max(cos(w + .94), 0.0), 54.0);
	reflection += pow(max(cos(w - 2.38), 0.0), 125.0) * .86;
	float trim = pow(abs(UV.y - .5) * 2.0, 8.0) * .28;
	float specks = step(.989, fract(sin(dot(floor(UV * vec2(190.0, 150.0)), vec2(12.99,78.23))) * 43758.54));
	ALBEDO = mix(vec3(.26,.17,.48), vec3(.83,.56,.98), clamp(reflection + fresnel * .59, 0.0, 1.0));
	ALPHA = (.035 + fresnel * .48 + reflection * .25 + trim + specks * .08) * intensity;
}
