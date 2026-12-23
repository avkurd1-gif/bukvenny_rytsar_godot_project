shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, fog_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	vec4 c = texture(paint, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}

// Stones and trees already carry painted light, so their shade stays faint.
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT = mix(vec3(0.86, 0.88, 0.94), vec3(1.0), ATTENUATION);
	}
}
