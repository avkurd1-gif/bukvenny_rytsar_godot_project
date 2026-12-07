shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float exposure = 1.08;
uniform float image_contrast = 1.08;
uniform float saturation = 1.08;
uniform float bloom = .55;

void fragment() {
	vec3 base = textureLod(scene_color, SCREEN_UV, 0.0).rgb;
	if (bloom > .01) {
		vec3 near_light = textureLod(scene_color, SCREEN_UV, 3.0).rgb;
		vec3 soft_light = textureLod(scene_color, SCREEN_UV, 5.0).rgb;
		float intensity = max(near_light.r, max(near_light.g, near_light.b));
		float halo = max(soft_light.r, max(soft_light.g, soft_light.b));
		base += (near_light * smoothstep(.38, .80, intensity) * .43
			+ soft_light * smoothstep(.32, .79, halo) * .25) * bloom;
	}
	base = max(vec3(0.0), (base - .25) * image_contrast + .25) * exposure;
	float luma = dot(base, vec3(.2126, .7152, .0722));
	base = max(mix(vec3(luma), base, saturation), vec3(0.0));
	// Soft filmic highlight shoulder, preserving moderate and shadow values.
	vec3 top = max(base - .64, vec3(0.0));
	base = min(base, vec3(.64)) + top / (1.0 + top * 2.1);
	COLOR = vec4(base, 1.0);
}
