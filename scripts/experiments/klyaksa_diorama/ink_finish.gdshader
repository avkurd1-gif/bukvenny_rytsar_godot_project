shader_type canvas_item;
render_mode unshaded;

uniform sampler2D relief_map : filter_linear, repeat_disable;
uniform sampler2D idle_relief_map : filter_linear, repeat_disable;
uniform sampler2D attack_relief_map : filter_linear, repeat_disable;
uniform sampler2D attack_frames : source_color, filter_linear, repeat_disable;
uniform sampler2D idle_frames : source_color, filter_linear, repeat_disable;
uniform sampler2D attack_flow_map : filter_linear, repeat_disable;
uniform vec2 actor_texel;
uniform vec2 idle_texel;
uniform vec2 attack_texel;
uniform float attack_phase = 0.0;
uniform vec2 attack_cell;
uniform vec2 attack_next_cell;
uniform float attack_idle_weight = 0.0;
uniform vec2 attack_idle_cell;
uniform vec4 attack_idle_uv;
uniform vec3 key_direction = vec3(-.5200, .6293, .5775);
uniform float metal_highlights = 1.0;
uniform float volume = 1.0;
uniform float roughness = .37;
uniform float rim_light = .72;
uniform int finish = 3;
varying vec4 pose_tint;

void vertex() {
	pose_tint = COLOR;
}

vec4 sample_cell(sampler2D atlas, vec2 uv, vec2 cell, vec2 extent, vec2 texel) {
	vec2 inside = step(cell, uv) * (1.0 - step(cell + extent, uv));
	return texture(atlas, clamp(uv, cell + texel * .5, cell + extent - texel * .5)) * inside.x * inside.y;
}

vec4 attack_flow(vec2 uv, vec2 extent) {
	// Each cell packs forward XY in red/green and backward XY in blue/alpha.
	vec2 inset = .5 / vec2(textureSize(attack_flow_map, 0));
	vec2 coord = clamp(uv, attack_cell + inset, attack_cell + extent - inset);
	return (texture(attack_flow_map, coord) - 128.0 / 255.0) * 64.0;
}

void blend_pose(inout vec4 art, inout vec4 surface, vec4 other_art, vec4 other_surface, float phase) {
	float a = art.a * (1.0 - phase);
	float b = other_art.a * phase;
	float alpha = a + b;
	// Weight color and relief by coverage so transparent texels never darken the silhouette.
	art = vec4((art.rgb * a + other_art.rgb * b) / max(alpha, .00001), alpha);
	surface = (surface * a + other_surface * b) / max(alpha, .00001);
}

void interpolate_attack(vec2 uv, inout vec4 art, inout vec4 surface) {
	const vec2 ATTACK_EXTENT = vec2(.25);
	if (attack_phase > 0.0) {
		vec4 flow = attack_flow(uv, ATTACK_EXTENT);
		vec2 forward = attack_phase * attack_texel;
		vec2 backward = (1.0 - attack_phase) * attack_texel;
		vec2 from = uv - attack_flow(uv - flow.rg * forward, ATTACK_EXTENT).rg * forward;
		vec2 to = uv - attack_flow(uv - flow.ba * backward, ATTACK_EXTENT).ba * backward + attack_next_cell - attack_cell;
		art = sample_cell(attack_frames, from, attack_cell, ATTACK_EXTENT, attack_texel);
		surface = texture(attack_relief_map, from);
		vec4 next = sample_cell(attack_frames, to, attack_next_cell, ATTACK_EXTENT, attack_texel);
		blend_pose(art, surface, next, texture(attack_relief_map, to), attack_phase);
	}
	if (attack_idle_weight > 0.0) {
		vec2 at = attack_idle_uv.xy + ((uv - attack_cell) / ATTACK_EXTENT) * attack_idle_uv.zw;
		vec2 pixel = (floor(at / idle_texel) + .5) * idle_texel;
		vec4 idle = sample_cell(idle_frames, pixel, attack_idle_cell, vec2(.125), idle_texel);
		blend_pose(art, surface, idle, texture(idle_relief_map, at), attack_idle_weight);
	}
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
			interpolate_attack(UV, art, surface);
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
		vec3 pigment = art.rgb * pose_tint.rgb;

		vec3 lit = pigment * (1.0 + (incident - .56) * contrast * amount * volume);
		vec3 wet_light = vec3(.38, .11, .57) * gloss * wet * polish * metal_highlights * .52;
		vec3 bounce = vec3(.098, .014, .083) * violet_fill * wet * rim_light * .74;
		vec3 surface_light = (wet_light + bounce) * headroom;
		if (finish == 3) {
			float raised = smoothstep(.34, .89, incident);
			float recessed = 1.0 - smoothstep(.12, .66, incident);
			float shape_strength = min(volume, 1.0);
			lit = pigment * (1.0 - .56 * recessed * amount * shape_strength);
			wet_light = vec3(.46, .26, .70) * gloss * wet * metal_highlights;
			float midtones = smoothstep(.12, .37, value) * (1.0 - smoothstep(.68, .94, value));
			vec3 upper_light = vec3(.24, .33, .77) * raised * mix(.42, 1.0, wet) * shape_strength;
			surface_light = (wet_light + bounce) * headroom + upper_light * midtones;
		}
		COLOR = vec4(lit + surface_light * amount * pose_tint.rgb, art.a * pose_tint.a);
	}
}
