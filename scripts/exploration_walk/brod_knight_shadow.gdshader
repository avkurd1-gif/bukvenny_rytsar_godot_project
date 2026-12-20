shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec2 direction = vec2(0.0, 1.0);

void fragment() {
	vec2 ground = (UV - vec2(.5)) * 2.0;
	vec2 side = vec2(-direction.y, direction.x);
	float along = dot(ground, direction);
	float across = dot(ground, side);
	float contact = 1.0 - smoothstep(.10, 1.0, length(vec2(along / .34, across / .27)));
	float falloff = 1.0 - smoothstep(.08, 1.0, length(vec2((along - .24) / .64, across / .33)));
	ALBEDO = vec3(.022, .025, .030);
	ALPHA = max(contact * .60, falloff * .28);
}
