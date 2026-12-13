shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float opacity = .55;

void fragment() {
	float radius = length((UV - .5) * 2.0);
	ALBEDO = vec3(.012, .018, .030);
	ALPHA = (1.0 - smoothstep(.20, .98, radius)) * opacity;
}
