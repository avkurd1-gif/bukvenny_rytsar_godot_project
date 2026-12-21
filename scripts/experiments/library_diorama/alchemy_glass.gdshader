shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform float intensity = 1.0;

varying float near_glass;
void vertex() {
	near_glass = smoothstep(4.62,6.21,MODEL_MATRIX[3].z);
}
void fragment() {
	float fresnel = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 2.5);
	float w = UV.x * 6.283185307;
	float reflection = pow(max(cos(w + .94), 0.0), mix(54.,13.,near_glass));
	reflection += pow(max(cos(w - 2.38), 0.0), mix(125.,21.,near_glass)) * .86;
	float trim = pow(abs(UV.y - .5) * 2.0, 8.0) * .28;
	float specks = step(.989, fract(sin(dot(floor(UV * vec2(190.0, 150.0)), vec2(12.99,78.23))) * 43758.54));
	ALBEDO = mix(vec3(.26,.17,.48), vec3(.95,.83,1.), clamp(reflection + fresnel * .59, 0.0, 1.0));
	ALPHA = (.035 + fresnel * .48 + reflection * .42 + trim + specks * .12) * intensity * (1.-.65*near_glass);
}
