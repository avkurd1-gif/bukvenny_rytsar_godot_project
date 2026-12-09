shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D sky : source_color, filter_nearest, repeat_disable;

uniform bool lake_air = false;
varying float opening_extension;

void vertex() {
	opening_extension = 0.0;
	if (lake_air) {
		opening_extension = (1.0 - smoothstep(.035, .44, abs(INV_VIEW_MATRIX[2].y))) * 3.15;
		// Keep the waterline in place while the same forest backdrop
		// fills the vertical field of view of the opening camera.
		VERTEX.y += (VERTEX.y + 3.25) * opening_extension;
	}
}

void fragment() {
	ALBEDO = texture(sky, vec2(UV.x, UV.y * (125.0 / 576.0))).rgb * vec3(.72, .77, .94);
	ALPHA = 1.0 - smoothstep(.30, .70, UV.y);
	if (lake_air) {
		float original_y = 1.0 - (1.0 - UV.y) * (1.0 + opening_extension);
		vec2 uv = vec2(UV.x, max(0.0, original_y) * (125.0 / 576.0));
		vec2 soft = 1.45 / vec2(textureSize(sky, 0));
		vec3 forest = texture(sky, uv).rgb * .42
			+ texture(sky, uv + soft * vec2(.84, .74)).rgb * .29
			+ texture(sky, uv - soft * vec2(.90, .64)).rgb * .29;
		ALBEDO = mix(forest * vec3(.66, .72, .87), vec3(.097, .112, .16),
			smoothstep(.10, .78, original_y) * .77);
		if (opening_extension > .0) {
			float skyline = smoothstep(-.24, .12, original_y);
			ALBEDO = mix(vec3(.067, .082, .131), ALBEDO, skyline);
		}
		ALPHA = (1.0 - smoothstep(.30, .70, original_y)) * .78;
	}
}
