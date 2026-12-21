shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

// The ruins use an independent lens. Keep the settings interface of DioramaProfile.
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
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

vec3 view_at(vec2 uv, float depth, mat4 inverse_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
#endif
	vec4 result = inverse_projection * vec4(ndc, 1.0);
	return result.xyz / result.w;
}

float ruins_blur_radius(vec3 world, float focus_depth, float plane) {
	float tilt = tan(focus_tilt);
	float tilted_plane = plane + (world.y - focus_center.y) * tilt;
	if (!auto_focus) {
		float blur = tilted_plane > 0.0 ? near_blur : far_blur;
		float defocus = smoothstep(focus_width, focus_width + falloff * 1.65, abs(tilted_plane));
		return min(15.0, defocus * blur * 8.0 * strength * focus_depth);
	}
	// The field occupies -5.54..5.54. Keep the knight at either end of it sharp.
	float guard = max(0.,focus_width-.48);
	float softness = max(.5,falloff/3.2);
	float forward = world.z + world.y * (tilt - .14054);
	float front = smoothstep(5.59+guard,5.59+guard+2.55*softness,forward);
	float sides = smoothstep(7.81+guard,7.81+guard+3.16*softness,abs(world.x));
	float beyond = smoothstep(7.08+guard,7.08+guard+10.2*softness,-forward);
	float architecture = smoothstep(.08,.98,world.y);
	float fore = front * (.59+.41*architecture);
	float lateral = sides * (.19+.42*architecture)*smoothstep(-7.2,5.6,forward);
	float blur = max(fore,lateral) * near_blur * 8.6;
	float mist = beyond * far_blur * mix(6.4,2.05,smoothstep(25.,47.,-world.z));
	return min(18., max(blur,mist)*strength*focus_depth);
}

vec3 ruins_aperture_sample(vec2 uv, float radius, float depth, mat4 inverse_projection, vec2 viewport_size) {
	float lod = clamp(log2(max(.01, radius * viewport_size.y / 576.0)) - 1.34, 0.0, 3.52);
	vec3 weighted = textureLod(scene_color, uv, lod).rgb;
	float mass = 1.0;
	vec2 aperture = vec2(1.0, .86) * radius * (viewport_size.y / 576.0) / viewport_size;
	for (int i = 0; i < 12; i++) {
		if (i >= taps) { break; }
		float turn = float(i) * 2.399963;
		float ring = sqrt((float(i) + .45) / float(taps)) * .69;
		vec2 at = uv + vec2(cos(turn), sin(turn)) * aperture * ring;
		float sample_depth = -view_at(at, texture(scene_depth, at).r, inverse_projection).z;
		float separation = (sample_depth - depth) / max(depth, 1.0);
		float weight = 1.0 - smoothstep(.048, .142, abs(separation));
		weighted += textureLod(scene_color, at, lod).rgb * weight;
		mass += weight;
	}
	return weighted / mass;
}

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
	float radius = ruins_blur_radius(world, perspective, plane);
	vec3 shaded = textureLod(scene_color, uv, 0.0).rgb;
	if (dof && radius > .7 && raw > .00001) {
		vec3 softened = ruins_aperture_sample(uv, radius, -view.z, INV_PROJECTION_MATRIX, VIEWPORT_SIZE);
		shaded = mix(shaded, softened, smoothstep(.9, 3.9, radius));
	}
	if (ao > .01 && raw > .00001) {
		vec2 px = vec2(3.55 * VIEWPORT_SIZE.y / 720.) / VIEWPORT_SIZE;
		float contact = contact_at(uv + px, view.z, INV_PROJECTION_MATRIX)
			+ contact_at(uv - px, view.z, INV_PROJECTION_MATRIX);
		if (taps > 4) {
			contact += contact_at(uv + vec2(-px.x, px.y) * 1.5, view.z, INV_PROJECTION_MATRIX)
				+ contact_at(uv + vec2(px.x, -px.y) * 1.5, view.z, INV_PROJECTION_MATRIX);
		}
		float in_focus = dof ? 1.-smoothstep(.72,4.,radius) : 1.;
		shaded *= 1.-clamp(contact * ao * .215,0.,.48)*in_focus;
	}
	// Depth-separated bands of twilight. Preserve unlit seams, gameplay and the sky.
	float air = smoothstep(7.4,28.,-world.z)*(1.-smoothstep(27.,52.,-world.z));
	float low = 1.-smoothstep(.2,4.2,world.y);
	float density = clamp(air*(.34+.63*low)*fog_density,0.,.73);
	vec3 fog_light = mix(vec3(.25,.099,.154),vec3(.214,.262,.376),smoothstep(.0,4.,world.y));
	ALBEDO = mix(shaded, fog_light,density * step(.00001,raw));
	ALPHA = 1.0;
}
