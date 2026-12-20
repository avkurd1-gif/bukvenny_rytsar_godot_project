vec3 ruins_haze_tint(float distance_from_arena) {
	float wine = smoothstep(15.0, 62.0, distance_from_arena);
	return mix(vec3(.25, .285, .335), vec3(.275, .174, .223), wine);
}
