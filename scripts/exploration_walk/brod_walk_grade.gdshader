shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float focus_strength : hint_range(0.0, 2.0) = 1.25;

void fragment() {
	vec2 at = SCREEN_UV;
	float away = max(1.0 - smoothstep(.09, .53, at.y), smoothstep(.78, 1.0, at.y) * .56);
	vec3 base = textureLod(scene_color, at, away * focus_strength).rgb;
	vec3 soft = textureLod(scene_color, at, 3.2).rgb;
	vec3 glow = max(soft - vec3(.49, .46, .45), vec3(0.0)) * .27;
	float corners = smoothstep(.47, .73, length((at - .5) * vec2(.98, .84)));
	COLOR = vec4((base + glow) * (1.0 - corners * .19), 1.0);
}
