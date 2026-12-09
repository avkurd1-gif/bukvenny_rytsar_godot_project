shader_type canvas_item;
render_mode unshaded;

uniform sampler2D relief_map : filter_linear, repeat_disable;
uniform vec2 actor_texel;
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
	if (all(lessThan(abs(TEXTURE_PIXEL_SIZE - actor_texel), vec2(.00001)))) {
		vec4 art = texture(TEXTURE, UV);
		vec4 surface = texture(relief_map, UV);
		float amount = surface.b;
		float wet = surface.a;
		float curvature = finish == 1 ? .75 : (finish == 2 ? 1.05 : 1.28);
		float contrast = finish == 1 ? .27 : (finish == 2 ? .39 : .64);
		float polish = finish == 1 ? .40 : (finish == 2 ? 1.40 : .92);
		vec3 normal = normalize(vec3((surface.rg * 2.0 - 1.0) * volume * curvature, 1.0));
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
		COLOR.rgb = lit + (wet_light + bounce) * amount * headroom * pose_tint;
	}
}
