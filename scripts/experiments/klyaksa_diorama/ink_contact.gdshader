shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D actor : filter_linear, repeat_disable;
uniform float strength = 1.0;

void fragment() {
	float side = UV.x;
	float silhouette = max(texture(actor, vec2(side, .70)).a, texture(actor, vec2(side, .73)).a);
	silhouette = max(silhouette, texture(actor, vec2(side, .75)).a);
	float edge = sin(side * 48.0) * .035 + sin(side * 19.0 + 1.2) * .075;
	float bank = 1.0 - smoothstep(.07, .45 + edge, abs(UV.y - .46));
	ALBEDO = vec3(.045, .040, .086);
	ALPHA = bank * smoothstep(.03, .96, silhouette) * strength * .52;
}
