shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D frames : source_color, filter_nearest, repeat_disable;
uniform vec4 frame_rect;
uniform vec2 texel;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 ink_side = vec2(0.0, -1.0);
uniform float ink_light = 0.0;
uniform float moon_light = 1.0;
uniform vec3 key_direction = vec3(-.65, 1.15, .55);
uniform float lantern_warmth = 0.0;
uniform vec2 warm_side = vec2(0.0);
uniform vec4 warm_color : source_color = vec4(1.0, .68, .31, 1.0);

float silhouette(vec2 uv) {
	vec2 lo = step(frame_rect.xy, uv);
	vec2 hi = step(uv, frame_rect.xy + frame_rect.zw - texel * .25);
	return texture(frames, uv).a * lo.x * lo.y * hi.x * hi.y;
}

void fragment() {
	vec4 art = texture(frames, UV);
	// The contour light is painted by the material onto existing opaque pixels.
	float moon_edge = (1.0 - silhouette(UV + texel * vec2(key_direction.x, -key_direction.y))) * art.a;
	float ink_edge = (1.0 - silhouette(UV + texel * ink_side * 1.12)) * art.a;
	float exposed = smoothstep(.08, .68, max(art.r, max(art.g, art.b)));
	ALBEDO = art.rgb * tint.rgb + (vec3(.27, .34, .51) * moon_edge * moon_light * .22
		+ vec3(.38, .08, .30) * ink_edge * ink_light) * (.44 + .56 * exposed);
	float warm_edge = (1.0 - silhouette(UV + texel * warm_side * 1.25)) * art.a;
	ALBEDO += warm_color.rgb * warm_edge * lantern_warmth * .14 * exposed;
	ALPHA = art.a;
	ALPHA_SCISSOR_THRESHOLD = .45;
}
