shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 position_world;

void vertex() {
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 point = position_world.xz;
	float ripple = sin(point.y * 6.7 + sin(point.x * 1.8) * 2.3 - TIME * 1.55);
	float detail = sin(point.y * 12.8 + point.x * 2.1 + TIME * 0.84);
	float streak = smoothstep(0.76, 0.99, ripple * 0.77 + detail * 0.23);
	float sheen = pow(clamp(1.0 - dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.8);
	ALBEDO = mix(vec3(0.096, 0.132, 0.152), vec3(0.29, 0.33, 0.38), sheen * 0.50 + streak * 0.12);
	ROUGHNESS = 0.26;
	METALLIC = 0.15;
	SPECULAR = 0.62;
}
