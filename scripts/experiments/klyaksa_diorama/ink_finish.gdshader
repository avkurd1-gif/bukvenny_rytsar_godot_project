shader_type canvas_item;
render_mode unshaded;

uniform sampler2D relief_map : filter_linear, repeat_disable;
uniform sampler2D idle_relief_map : filter_linear, repeat_disable;
uniform sampler2D attack_relief_map : filter_linear, repeat_disable;
uniform vec2 actor_texel;
uniform vec2 idle_texel;
uniform vec2 attack_texel;
uniform vec3 key_direction = vec3(-.5200, .6293, .5775);
uniform float metal_highlights = 1.0;
uniform float volume = 1.0;
uniform float roughness = .37;
uniform float rim_light = .72;
uniform int finish = 3;
varying vec3 pose_tint;

void vertex() {
	pose_tint = COLOR.rgb;
}

void fragment() {
	// The same canvas draws bubbles and the collapse pool with other textures.
	bool idle_atlas = all(lessThan(abs(TEXTURE_PIXEL_SIZE - idle_texel), vec2(.00001)));
	bool attack_atlas = all(lessThan(abs(TEXTURE_PIXEL_SIZE - attack_texel), vec2(.00001)));
	if (idle_atlas || attack_atlas || all(lessThan(abs(TEXTURE_PIXEL_SIZE - actor_texel), vec2(.00001)))) {
		vec4 art = texture(TEXTURE, UV);
		vec4 surface;
		if (attack_atlas) {
			surface = texture(attack_relief_map, UV);
		} else {
			surface = idle_atlas ? texture(idle_relief_map, UV) : texture(relief_map, UV);
		}
		float amount = surface.b;
		float wet = surface.a;
		float curvature = finish == 1 ? .75 : (finish == 2 ? 1.05 : 1.28);
		float contrast = finish == 1 ? .27 : .39;
		float polish = finish == 1 ? .40 : 1.40;
		vec2 slope = surface.rg * 2.0 - 1.0;
		// D lights the relief from above. Its texture rows increase downward.
		if (finish == 3) {
			slope.y = -slope.y;
		}
		vec3 normal = normalize(vec3(slope * volume * curvature, 1.0));
		float incident = dot(normal, key_direction);
		float half_cosine = max(dot(normal, normalize(key_direction + vec3(0.0, 0.0, 1.0))), 0.0);
		float gloss_width = clamp(roughness + (1.0 - wet) * .32, .12, .95);
		float gloss = pow(half_cosine, mix(72.0, 6.0, gloss_width));
		float violet_fill = max(dot(normal, normalize(vec3(-key_direction.x, .15, .55))), 0.0);
		float value = max(art.r, max(art.g, art.b));
		float headroom = 1.0 - smoothstep(.47, .89, value);

		vec3 lit = COLOR.rgb * (1.0 + (incident - .56) * contrast * amount * volume);
		vec3 wet_light = vec3(.38, .11, .57) * gloss * wet * polish * metal_highlights * .52;
		vec3 bounce = vec3(.098, .014, .083) * violet_fill * wet * rim_light * .74;
		vec3 surface_light = (wet_light + bounce) * headroom;
		if (finish == 3) {
			float raised = smoothstep(.34, .89, incident);
			float recessed = 1.0 - smoothstep(.12, .66, incident);
			float shape_strength = min(volume, 1.0);
			lit = COLOR.rgb * (1.0 - .56 * recessed * amount * shape_strength);
			wet_light = vec3(.46, .26, .70) * gloss * wet * metal_highlights;
			float midtones = smoothstep(.12, .37, value) * (1.0 - smoothstep(.68, .94, value));
			vec3 upper_light = vec3(.24, .33, .77) * raised * mix(.42, 1.0, wet) * shape_strength;
			surface_light = (wet_light + bounce) * headroom + upper_light * midtones;
		}
		COLOR.rgb = lit + surface_light * amount * pose_tint;
	}
}
