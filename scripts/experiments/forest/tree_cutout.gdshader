shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tree_atlas : source_color, repeat_disable, filter_nearest_mipmap;
uniform bool birch = false;

void fragment() {
	vec4 tree = texture(tree_atlas, UV);
	vec3 display_rgb = tree.rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	display_rgb = pow(display_rgb, vec3(1.0 / 2.2));
#endif
	float value = dot(display_rgb, vec3(.299, .587, .114));
	float tint = max(display_rgb.r, display_rgb.g) - display_rgb.b;
	// The baked matte is a light, nearly neutral gray. Bark and leaves have warmer pigments.
	float matte = smoothstep(.46, .62, value) * (1.0 - smoothstep(.036, .122, tint));
	if (birch) {
		float trunk = smoothstep(.55, .72, UV.y) * (1.0 - smoothstep(.05, .13, abs(UV.x - .5)));
		matte *= 1.0 - trunk;
	}
	ALBEDO = tree.rgb;
	ROUGHNESS = 1.0;
	ALPHA = tree.a * (1.0 - matte);
	ALPHA_SCISSOR_THRESHOLD = .40;
}
