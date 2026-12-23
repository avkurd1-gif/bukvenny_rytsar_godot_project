// Lit areas show the painting unchanged; moon shadows only tint it blue.
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT = mix(vec3(0.30, 0.34, 0.55), vec3(1.0), ATTENUATION);
	}
}
