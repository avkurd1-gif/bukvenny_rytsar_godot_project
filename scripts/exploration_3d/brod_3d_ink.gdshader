shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float pulse = 0.0;
varying vec2 ink_point;

void vertex() {
	ink_point = VERTEX.xz;
	float radius = length(VERTEX.xz);
	float turn = atan(VERTEX.z, VERTEX.x);
	float edge = sin(turn * 4.0 - TIME * 2.13) * 0.054 + sin(turn * 9.0 + TIME * 1.42) * 0.031;
	VERTEX.xz *= 1.0 + edge * radius;
}

void fragment() {
	float edge = smoothstep(0.71, 0.99, length(ink_point));
	float streak = sin(ink_point.y * 15.0 + sin(ink_point.x * 5.8 + TIME * 1.3) * 2.8 - TIME * 1.2);
	float glint = smoothstep(0.70, 1.0, streak) * (0.21 + 0.44 * pulse);
	ALBEDO = mix(vec3(0.027, 0.016, 0.048), vec3(0.14, 0.097, 0.186), glint + edge * 0.19);
	EMISSION = vec3(0.106, 0.047, 0.169) * (glint * 0.62 + edge * 0.27);
	ROUGHNESS = 0.27;
	METALLIC = 0.18;
	SPECULAR = 0.58;
}
