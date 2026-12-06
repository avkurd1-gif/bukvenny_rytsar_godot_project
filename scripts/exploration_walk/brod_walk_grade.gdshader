shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
void fragment() {
	vec2 at = SCREEN_UV;
	vec3 base = textureLod(scene_color, at, 0.0).rgb;
	vec3 near_light = textureLod(scene_color, at, 3.0).rgb;
	vec3 soft_light = textureLod(scene_color, at, 5.0).rgb;
	float warm = max(near_light.r - near_light.b * 1.35 - .11, 0.0);
	float halo = max(soft_light.r - soft_light.b * 1.22 - .048, 0.0);
	vec3 glow = vec3(1.0, .57, .26) * (warm * .55 + halo * .47);
	float corners = smoothstep(.34, .72, length((at - .5) * vec2(1.04, .92)));
	COLOR = vec4((base + glow) * (1.0 - corners * .28), 1.0);
}
