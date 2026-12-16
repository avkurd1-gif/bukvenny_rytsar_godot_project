#ifdef RUINS_OPTICS
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#else
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
#endif
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 focus_center;
uniform vec2 field_planes = vec2(-5.0, 5.0);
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
uniform float lateral_blur = 0.0;
uniform vec2 field_sides = vec2(-12.0, 12.0);
uniform bool lake_air = false;
uniform float fixed_time = -1.0;

#ifdef STREET_ATMOSPHERE
#include "res://scripts/experiments/brod_exit/street_atmosphere.gdshaderinc"
#endif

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

#ifdef RUINS_OPTICS
float ruins_blur_radius(vec3 world, float focus_depth, float plane) {
	float tilt = tan(focus_tilt);
	float tilted_plane = plane + (world.y - focus_center.y) * tilt;
	if (!auto_focus) {
		float blur = tilted_plane > 0.0 ? near_blur : far_blur;
		float defocus = smoothstep(focus_width, focus_width + falloff * 1.65, abs(tilted_plane));
		return min(15.0, defocus * blur * 8.0 * strength * focus_depth);
	}
	// Keep the playable floor and the first line of rubble within the focal slab.
	float extra_focus = max(0.0, focus_width - .48);
	float transition = falloff / 3.2;
	float forward = world.z + world.y * (tilt - .14054);
	float front = smoothstep(5.05, 5.05 + 2.60 * transition, forward - extra_focus);
	float corner = smoothstep(6.85, 8.62, abs(world.x));
	float raised = smoothstep(.09, .62, world.y);
	float nearest_debris = front * corner * raised;
	float distant_floor = smoothstep(7.65, 7.65 + 4.95 * transition, world.z - extra_focus) * .26;
	float rear = smoothstep(12.7, 12.7 + 14.3 * transition, -forward - extra_focus);
	float near_radius = max(nearest_debris, distant_floor) * min(13.0, near_blur * 8.8);
	float far_radius = rear * min(8.7, far_blur * 5.2);
	return min(15.0, max(near_radius, far_radius) * strength * focus_depth);
}

vec3 ruins_aperture_sample(vec2 uv, float radius, vec3 base, float depth, mat4 inverse_projection, vec2 viewport_size) {
	float lod = clamp(log2(radius) - 1.65, 0.0, 2.45);
	vec3 weighted = base * .23 + textureLod(scene_color, uv, lod).rgb * .77;
	float mass = 1.0;
	vec2 aperture = vec2(1.0, .86) * radius * (viewport_size.y / 576.0) / viewport_size;
	for (int i = 0; i < 12; i++) {
		if (i >= taps) { break; }
		float turn = float(i) * 2.399963;
		float ring = sqrt((float(i) + .45) / float(taps)) * .69;
		vec2 at = uv + vec2(cos(turn), sin(turn)) * aperture * ring;
		float sample_depth = -view_at(at, texture(scene_depth, at).r, inverse_projection).z;
		float separation = (sample_depth - depth) / max(depth, 1.0);
		float weight = 1.0 - smoothstep(.022, .078, abs(separation));
		weighted += textureLod(scene_color, at, lod).rgb * weight;
		mass += weight;
	}
	return weighted / mass;
}

#else
vec3 aperture_sample(vec2 uv, vec2 radius, vec3 base, float depth, mat4 inverse_projection) {
	vec3 weighted = base * .58;
	float mass = .58;
	for (int i = 0; i < 12; i++) {
		if (i >= taps) { break; }
		float turn = float(i) * 2.399963;
		float aperture = .94 + .06 * cos(turn * 6.0);
		vec2 at = uv + vec2(cos(turn), sin(turn)) * radius * aperture
			* sqrt((float(i) + .43) / float(taps));
		float sample_depth = -view_at(at, texture(scene_depth, at).r, inverse_projection).z;
		float separation = (sample_depth - depth) / max(depth, 1.0);
		float rejection = smoothstep(-.095, -.026, separation) * (1.0 - smoothstep(.07, .19, separation));
		vec3 sample_color = texture(scene_color, at).rgb;
		float highlight = smoothstep(.49, .96, max(sample_color.r, max(sample_color.g, sample_color.b)));
		weighted += sample_color * (1.0 + highlight * (lake_air ? .86 : 1.45)) * rejection;
		mass += (1.0 + highlight * .50) * rejection;
	}
	return weighted / mass;
}

#endif

float contact_at(vec2 uv, float center_z, mat4 inverse_projection) {
	float z = view_at(uv, texture(scene_depth, uv).r, inverse_projection).z - center_z;
	return smoothstep(.028, .15, z) * (1.0 - smoothstep(.34, .92, z));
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
	float focal_depth = -(VIEW_MATRIX * vec4(focus_center, 1.0)).z;
	float perspective = clamp(focal_depth / max(-view.z, 1.0), .66, 1.55);
#ifdef RUINS_OPTICS
	float radius = ruins_blur_radius(world, perspective, plane);
#else
	float tilted_plane = plane + (world.y - focus_center.y) * tan(focus_tilt);
	vec2 limits = (auto_focus ? field_planes : vec2(0.0)) + vec2(-focus_width, focus_width);
	float near_coc = smoothstep(0.0, falloff * (lake_air ? .72 : 1.0), tilted_plane - limits.y) * near_blur;
	float far_coc = smoothstep(0.0, falloff * (lake_air ? 1.22 : 1.60), limits.x - tilted_plane) * far_blur;
	// The focal slab follows the arena in world space. Scale the aperture by depth,
	// and express its radius in image-height units across render resolutions.
	float coc = max(near_coc, far_coc);
	if (lateral_blur > .0) {
		float side = (VIEW_MATRIX * vec4(world - focus_center, 0.0)).x;
		float beyond = max(field_sides.x - side, side - field_sides.y);
		coc = max(coc, smoothstep(.0, falloff * 1.55, beyond) * lateral_blur);
	}
	float radius = min(lake_air ? 33.0 : 26.0, coc * (lake_air ? 19.0 : 15.0) * strength * perspective);
#endif
#ifdef STREET_ATMOSPHERE
	// Keep facade edges readable at low, almost horizontal camera pitches.
	float walls = smoothstep(4.1, 4.65, abs(world.x) / 1.3)
		* (1.0 - smoothstep(25.0, 29.5, -world.z / 1.3))
		* smoothstep(.18, .64, world.y);
	radius = mix(radius, min(radius, 2.15), walls);
#endif
#ifdef LIBRARY_OPTICS
	// At a grazing angle the widely spaced taps repeat thin shelves and book spines.
	float bookcases = smoothstep(8.65, 9.18, abs(world.x)) * smoothstep(.08, .38, world.y)
		* smoothstep(-10.2, -9.60, world.z) * (1.0 - smoothstep(8.70, 9.30, world.z));
	radius = mix(radius, min(radius, 1.55), bookcases);
#endif
#ifdef RUINS_OPTICS
	vec3 shaded = textureLod(scene_color, uv, 0.0).rgb;
#else
	vec3 shaded = texture(scene_color, uv).rgb;
#endif
	if (dof && radius > .7 && raw > .00001) {
#ifdef RUINS_OPTICS
		vec3 softened = ruins_aperture_sample(uv, radius, shaded, -view.z, INV_PROJECTION_MATRIX, VIEWPORT_SIZE);
		shaded = mix(shaded, softened, smoothstep(.9, 3.9, radius));
#else
		vec2 aperture = vec2(1.0, .87) * radius * (VIEWPORT_SIZE.y / 576.0) / VIEWPORT_SIZE;
		shaded = mix(shaded, aperture_sample(uv, aperture,
			shaded, -view.z, INV_PROJECTION_MATRIX), smoothstep(.7, 3.0, radius));
#endif
	}
	if (ao > .01 && raw > .00001) {
		vec2 px = 2.25 / VIEWPORT_SIZE;
		float contact = contact_at(uv + px, view.z, INV_PROJECTION_MATRIX)
			+ contact_at(uv - px, view.z, INV_PROJECTION_MATRIX);
		if (taps > 4) {
			contact += contact_at(uv + vec2(-px.x, px.y) * 1.5, view.z, INV_PROJECTION_MATRIX)
				+ contact_at(uv + vec2(px.x, -px.y) * 1.5, view.z, INV_PROJECTION_MATRIX);
		}
		shaded *= 1.0 - clamp(contact * ao * .15, 0.0, .39);
	}
	float distant = field_planes.x - plane;
#ifdef STREET_ATMOSPHERE
	float time = fixed_time < 0.0 ? TIME : fixed_time;
	ALBEDO = street_air(shaded, world, CAMERA_POSITION_WORLD, distant, raw, time);
#else
	float haze = smoothstep(1.0, 15.0, distant);
	float time = fixed_time < 0.0 ? TIME : fixed_time;
	float bank = noise_at(world.xz * vec2(.22, .39) + time * vec2(.025, -.075));
	float low_fog = 1.0 - smoothstep(.12, 1.65 + bank * .53, world.y);
	float ground_fog = smoothstep(.30, 5.9, distant) * low_fog * (.15 + bank * .31);
	float fog = (haze * .43 + ground_fog) * fog_density;
	if (lake_air) {
		float clear_water = smoothstep(.0, 6.0, distant);
		fog = (haze * .28 + ground_fog * clear_water * .67) * fog_density;
	}
	float ember = exp(-length((world - lantern_position) * vec3(.29, .71, .31)));
	vec3 mist_color = lake_air ? vec3(.106, .121, .173) : vec3(.13, .154, .22);
	vec3 mist = mix(mist_color, vec3(.30, .208, .15), clamp(ember * lantern_strength, 0.0, 1.0));
	vec3 ray = world - CAMERA_POSITION_WORLD;
	vec3 direction = normalize(ray);
	vec3 toward_lamp = lantern_position - CAMERA_POSITION_WORLD;
	float along_ray = dot(toward_lamp, direction);
	vec3 offset = direction * clamp(along_ray, 0.0, length(ray)) - toward_lamp;
	float light_scatter = exp(-dot(offset, offset) * 2.9) * lantern_strength;
	ALBEDO = mix(shaded, mist, clamp(fog, 0.0, .76)) + vec3(.19, .072, .023) * light_scatter;
#endif
	ALPHA = 1.0;
}
