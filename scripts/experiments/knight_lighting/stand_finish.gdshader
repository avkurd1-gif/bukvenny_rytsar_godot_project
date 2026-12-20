shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D frames : source_color, filter_nearest, repeat_disable;
uniform sampler2D relief_map : filter_linear, repeat_disable;
uniform vec4 frame_rect;
uniform vec2 texel;
uniform vec3 key_direction = vec3(-.5200, .6293, .5775);
uniform float metal_highlights = 1.0;
uniform float volume = 1.0;
uniform float roughness = .39;
uniform float rim_light = .72;
uniform int finish = 1;
uniform bool billboard = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float moon_light = 1.0;
uniform vec2 ink_side = vec2(0.0, -1.0);
uniform float ink_light = 0.0;
uniform float lantern_warmth = 0.0;
uniform vec2 warm_side = vec2(0.0);
uniform vec4 warm_color : source_color = vec4(1.0, .68, .31, 1.0);

void vertex() {
	if (billboard) {
		vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * scale.x,
			INV_VIEW_MATRIX[1] * scale.y, INV_VIEW_MATRIX[2] * scale.z, MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

float local_alpha(vec2 uv) {
	vec2 lo = step(frame_rect.xy, uv);
	vec2 hi = step(uv, frame_rect.xy + frame_rect.zw - texel * .25);
	return texture(frames, uv).a * lo.x * lo.y * hi.x * hi.y;
}

void fragment() {
	vec4 paint = texture(frames, UV);
	vec2 frame_uv = (UV - frame_rect.xy) / frame_rect.zw;
	vec2 surface_uv = clamp(UV, frame_rect.xy + texel * .5, frame_rect.xy + frame_rect.zw - texel * .5);
	vec4 surface = texture(relief_map, surface_uv);
	float gold = surface.a;
	float metal = max(surface.b, gold);
	float cloth = 1.0 - metal;

	// B uses a broad key, C a polished alloy, D deeper paint relief and a satin finish.
	float curvature = finish == 1 ? .72 : (finish == 2 ? 1.05 : 1.55);
	float contrast = finish == 1 ? .37 : (finish == 2 ? .63 : 1.04);
	float alloy = finish == 1 ? .49 : (finish == 2 ? 1.65 : .91);
	float satin = finish == 1 ? .23 : (finish == 2 ? -.105 : .095);
	vec3 normal = normalize(vec3((surface.rg * 2.0 - 1.0) * volume * curvature, 1.0));

	float key = clamp(dot(normal, key_direction), 0.0, 1.0);
	float half_value = max(dot(normal, normalize(key_direction + vec3(0.0, 0.0, 1.0))), 0.0);
	float micro_roughness = clamp(roughness + satin + cloth * .34 + gold * .045, .12, .95);
	float lobe = pow(half_value, mix(95.0, 8.0, micro_roughness));
	float broad = pow(half_value, 6.0) * .19;
	float top = 1.0 - smoothstep(.18, .95, frame_uv.y);
	float original_value = max(paint.r, max(paint.g, paint.b));

	vec3 shadow = mix(vec3(.60, .64, .79), vec3(.76, .64, .46), gold);
	vec3 local_key = mix(vec3(.88, .97, 1.08), vec3(1.03, .93, .73), gold);
	local_key *= mix(vec3(1.0), vec3(1.36, 1.10, .83), lantern_warmth);
	vec3 shading = mix(shadow, local_key, smoothstep(.12, .96, key));
	float body = .91 + (key - .49) * contrast * volume;
	vec3 color = paint.rgb * body * mix(vec3(1.0), shading, min(volume * .71, .91));
	float readable_metal = smoothstep(.075, .38, original_value);
	vec3 reflected_key = mix(vec3(.58, .69, .89), vec3(.97, .68, .28), gold);
	color += reflected_key * (lobe * .84 + broad) * metal * readable_metal * alloy
		* metal_highlights * (.18 + top * .145);
	color += paint.rgb * cloth * key * top * (.085 + .042 * float(finish));
	if (finish == 3) {
		float painted_fold = smoothstep(.47, .94, key) * cloth * min(volume, 1.0);
		color *= mix(vec3(1.0), vec3(.76, .83, .91), cloth * min(volume, 1.0));
		color += vec3(.12, .17, .24) * painted_fold * smoothstep(.14, .42, original_value);
	}

	vec2 edge_direction = vec2(key_direction.x, -key_direction.y) * 1.32;
	float edge = (1.0 - local_alpha(UV + texel * edge_direction)) * paint.a;
	color += mix(vec3(.207, .273, .407), vec3(.45, .29, .13), gold)
		* edge * rim_light * (.20 + top * .23) * (.42 + readable_metal * .58);
	if (finish == 3) {
		// The dark blue pixels at the hem belong to the fabric too.
		// Use the atlas shading there to retain the original shape of its folds.
		float painted_cape = step(max(paint.r, paint.g) * 1.22 + .003, paint.b);
		float lower_cape = smoothstep(.60, .73, frame_uv.y) * (1.0 - step(.835, frame_uv.y));
		color = mix(color, paint.rgb, painted_cape * lower_cape);
	}
	float ink_edge = (1.0 - local_alpha(UV + texel * ink_side * 1.12)) * paint.a;
	float warm_edge = (1.0 - local_alpha(UV + texel * warm_side * 1.36)) * paint.a;
	color += warm_color.rgb * warm_edge * lantern_warmth * (.095 + metal * .19);
	ALBEDO = color * tint.rgb * mix(.79, 1.0, moon_light)
		+ vec3(.38, .08, .30) * ink_edge * ink_light * (.44 + .56 * readable_metal);
	ALPHA = paint.a;
	ALPHA_SCISSOR_THRESHOLD = .45;
}
