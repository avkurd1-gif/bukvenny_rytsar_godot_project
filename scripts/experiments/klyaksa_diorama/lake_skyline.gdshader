shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D sky : source_color, filter_nearest, repeat_disable;

uniform bool lake_air = false;

void fragment() {
	ALBEDO = texture(sky, vec2(UV.x, UV.y * (125.0 / 576.0))).rgb * vec3(.72, .77, .94);
	ALPHA = 1.0 - smoothstep(.30, .70, UV.y);
	if (lake_air) {
		vec2 uv = vec2(UV.x, UV.y * (125.0 / 576.0));
		vec2 soft = 1.45 / vec2(textureSize(sky, 0));
		vec3 forest = texture(sky, uv).rgb * .42
			+ texture(sky, uv + soft * vec2(.84, .74)).rgb * .29
			+ texture(sky, uv - soft * vec2(.90, .64)).rgb * .29;
		ALBEDO = mix(forest * vec3(.66, .72, .87), vec3(.097, .112, .16),
			smoothstep(.10, .78, UV.y) * .77);
		ALPHA *= .78;
	}
}
