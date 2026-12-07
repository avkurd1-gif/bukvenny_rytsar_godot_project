shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 focus_center;
uniform vec2 focus_band = vec2(.15, .85);
uniform float field_reach = 5.0;
uniform bool dof = true;
uniform bool auto_focus = true;
uniform float strength = 1.0;
uniform float focus_width = 2.5;
uniform float near_blur = 1.1;
uniform float far_blur = 1.0;
uniform float falloff = 3.5;
uniform float focus_tilt = .17453;
uniform float fog_density = .8;
uniform float ao = .85;
uniform int taps = 6;
uniform vec3 lantern_position;
uniform float lantern_strength = 1.0;

vec3 view_at(vec2 uv, float depth, mat4 inverse_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
#endif
	vec4 result = inverse_projection * vec4(ndc, 1.0);
	return result.xyz / result.w;
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 sample_cell = vec4(dot(cell, vec2(127.1, 311.7)));
	vec4 corners = fract(sin(sample_cell + vec4(0.0, 127.1, 311.7, 438.8)) * 43758.54);
	return mix(mix(corners.x, corners.y, part.x), mix(corners.z, corners.w, part.x), part.y);
}

vec3 aperture_sample(vec2 uv, vec2 radius, vec3 base, float depth, mat4 inverse_projection) {
	vec3 weighted = base * .8;
	float mass = .8;
	for (int i = 0; i < 12; i++) {
		if (i >= taps) { break; }
		float turn = float(i) * 2.399963;
		vec2 at = uv + vec2(cos(turn), sin(turn)) * radius * sqrt((float(i) + .6) / float(taps));
		float sample_depth = -view_at(at, texture(scene_depth, at).r, inverse_projection).z;
		float rejection = 1.0 - smoothstep(max(.22, depth * .024), max(.69, depth * .085), abs(sample_depth - depth));
		vec3 sample_color = texture(scene_color, at).rgb;
		float highlight = 1.0 + smoothstep(.44, .91, max(sample_color.r, max(sample_color.g, sample_color.b))) * .75;
		float weight = rejection * highlight;
		weighted += sample_color * weight;
		mass += weight;
	}
	return weighted / mass;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float raw = texture(scene_depth, uv).r;
	vec3 view = view_at(uv, raw, INV_PROJECTION_MATRIX);
	vec3 world = (INV_VIEW_MATRIX * vec4(view, 1.0)).xyz;
	vec2 toward_eye = normalize((CAMERA_POSITION_WORLD - focus_center).xz);
	float plane = dot((world - focus_center).xz, toward_eye);
	float tilted_plane = plane + (world.y - focus_center.y) * tan(focus_tilt);
	float before = 1.0 - smoothstep(focus_band.x - .09, focus_band.x, uv.y);
	float beyond = smoothstep(focus_band.y, focus_band.y + .09, uv.y);
	float screen_margin = max(before, beyond);
	float reach = (auto_focus ? field_reach : 0.0) + focus_width;
	float near_coc = smoothstep(0.0, falloff, tilted_plane - reach) * near_blur;
	float far_coc = smoothstep(0.0, falloff, -tilted_plane - reach) * far_blur;
	float radius = min(19.0, max(near_coc, far_coc) * 17.0 * strength * screen_margin);
	vec3 shaded = texture(scene_color, uv).rgb;
	if (dof && radius > .7 && raw > .00001) {
		shaded = mix(shaded, aperture_sample(uv, vec2(1.0, .84) * radius / VIEWPORT_SIZE,
			shaded, -view.z, INV_PROJECTION_MATRIX), smoothstep(.7, 3.0, radius));
	}
	if (ao > .01 && raw > .00001) {
		vec2 px = 2.0 / VIEWPORT_SIZE;
		float right = view_at(uv + vec2(px.x, 0), texture(scene_depth, uv + vec2(px.x, 0)).r, INV_PROJECTION_MATRIX).z;
		float up = view_at(uv + vec2(0, px.y), texture(scene_depth, uv + vec2(0, px.y)).r, INV_PROJECTION_MATRIX).z;
		float contact = smoothstep(.025, .17, max(right - view.z, up - view.z));
		contact *= 1.0 - smoothstep(.19, .58, max(right - view.z, up - view.z));
		shaded *= 1.0 - contact * ao * .22;
	}
	float edge_fog = smoothstep(field_reach + .45, field_reach + 11.0, -plane);
	float bank = noise_at(world.xz * vec2(.16, .29) + TIME * vec2(.02, -.09));
	float low_fog = 1.0 - smoothstep(.06, 2.0, world.y);
	float fog = edge_fog * (.28 + low_fog * (.13 + .36 * bank)) * fog_density;
	float ember = exp(-length((world - lantern_position) * vec3(.32, .56, .32)));
	vec3 mist = mix(vec3(.12, .15, .24), vec3(.29, .20, .14), ember * lantern_strength * .50);
	ALBEDO = mix(shaded, mist, clamp(fog, 0.0, .76));
	ALPHA = 1.0;
}
