shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float exposure = 1.08;
uniform float image_contrast = 1.08;
uniform float saturation = 1.08;
uniform float bloom = .55;
uniform float vignette = 0.0;

void fragment() {
	vec3 base = textureLod(scene_color, SCREEN_UV, 0.0).rgb;
	if (bloom > .01) {
		vec3 near_light = textureLod(scene_color, SCREEN_UV, 2.4).rgb;
		vec3 soft_light = textureLod(scene_color, SCREEN_UV, 4.65).rgb;
		float intensity = max(near_light.r, max(near_light.g, near_light.b));
		float halo = max(soft_light.r, max(soft_light.g, soft_light.b));
		base += (near_light * smoothstep(.47, .83, intensity) * .42
			+ soft_light * smoothstep(.33, .74, halo) * .31) * bloom;
	}
	base = max(vec3(0.0), (base - .25) * image_contrast + .25) * exposure;
	float luma = dot(base, vec3(.2126, .7152, .0722));
	base = max(mix(vec3(luma), base, saturation), vec3(0.0));
	// Soft filmic highlight shoulder, preserving moderate and shadow values.
	float peak = max(base.r, max(base.g, base.b));
	float shoulder = max(peak - .66, 0.0);
	base *= (min(peak, .66) + shoulder / (1.0 + shoulder * 2.7)) / max(peak, .00001);
	float edge = smoothstep(.47, 1.0, length((SCREEN_UV - .5) * vec2(1.38, 1.54)));
	base *= 1.0 - edge * vignette;
	COLOR = vec4(base, 1.0);
}
