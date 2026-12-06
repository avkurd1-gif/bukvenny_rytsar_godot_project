shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D sky : source_color, filter_nearest, repeat_disable;

void fragment() {
	ALBEDO = texture(sky, vec2(UV.x, UV.y * (125.0 / 576.0))).rgb * vec3(.72, .77, .94);
	ALPHA = 1.0 - smoothstep(.30, .70, UV.y);
}
