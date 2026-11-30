shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 mist_color : source_color = vec4(0.25, 0.43, 0.67, 0.38);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float drift = sin(p.x * 8.3 + p.y * 1.7 + TIME * 0.27) * 0.09;
	float softness = 1.0 - smoothstep(0.0, 1.0, length(p));
	ALBEDO = mist_color.rgb;
	ALPHA = softness * softness * (0.78 + drift) * mist_color.a;
}
