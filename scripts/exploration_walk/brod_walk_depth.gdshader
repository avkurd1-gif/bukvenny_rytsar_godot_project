shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 focus_position;
uniform float blur_scale = 1.0;
uniform float horizon_haze : hint_range(0.0, 1.0) = .74;
uniform float fog_density = 1.0;
uniform vec3 lantern_position;
uniform float lantern_strength = 1.0;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.54);
}

float noise_at(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), part.x), part.y);
}

vec3 soft_scene(vec2 uv, vec2 step_size) {
	vec3 color = texture(scene_color, uv).rgb * .20;
	color += texture(scene_color, uv + step_size * vec2(1.0, .28)).rgb * .11;
	color += texture(scene_color, uv - step_size * vec2(1.0, .28)).rgb * .11;
	color += texture(scene_color, uv + step_size * vec2(.28, -1.0)).rgb * .11;
	color += texture(scene_color, uv - step_size * vec2(.28, -1.0)).rgb * .11;
	color += texture(scene_color, uv + step_size * vec2(.69, .77)).rgb * .09;
	color += texture(scene_color, uv - step_size * vec2(.69, .77)).rgb * .09;
	color += texture(scene_color, uv + step_size * vec2(.77, -.69)).rgb * .09;
	color += texture(scene_color, uv - step_size * vec2(.77, -.69)).rgb * .09;
	return color;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float raw_depth = texture(scene_depth, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw_depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view /= view.w;
	vec3 world = (INV_VIEW_MATRIX * view).xyz;
	vec2 toward_camera = normalize((CAMERA_POSITION_WORLD - focus_position).xz);
	float plane = dot((world - focus_position).xz, toward_camera);
	float foreground = smoothstep(1.9, 6.6, plane);
	float background = smoothstep(2.8, 11.0, -plane + max(world.y - 2.0, 0.0) * .77);
	float blur = max(foreground, background * .93);
	float blur_pixels = blur * blur_scale * 12.0;
	vec3 color = texture(scene_color, SCREEN_UV).rgb;
	if (blur_pixels > .6) {
		vec2 radius = vec2(1.0, .87) * blur_pixels / VIEWPORT_SIZE;
		color = mix(color, soft_scene(SCREEN_UV, radius), smoothstep(.6, 2.1, blur_pixels));
	}

	// Fog increases behind the sharp street. Drifting near-ground banks follow the world.
	float distance_haze = smoothstep(3.6, 21.0, -plane) * horizon_haze;
	vec2 wind = TIME * vec2(-.042, .20);
	float drift = noise_at(world.xz * vec2(.28, .14) - wind);
	float wisps = noise_at(world.xz * vec2(.83, .38) - wind * 1.4);
	float ground_haze = (1.0 - smoothstep(.15, 1.8, world.y)) * (.045 + .33 * pow(drift, 1.5));
	ground_haze *= mix(.66, 1.0, wisps) * mix(.34, 1.0, smoothstep(-.4, 7.5, abs(plane)));
	float clear_surface = step(.00001, raw_depth);
	vec3 mist = mix(vec3(.19, .27, .34), vec3(.35, .44, .49), drift * .35);
	float lamp = exp(-length((world - lantern_position) * vec3(.42, .40, .38)));
	mist = mix(mist, vec3(.65, .40, .23), lamp * .77 * lantern_strength);
	vec3 shadows = vec3(.008, .020, .022);
	color = color * vec3(1.03, 1.09, .97) + shadows;
	float haze = clamp((distance_haze + ground_haze * (1.0 - distance_haze)) * fog_density, 0.0, 1.0);
	ALBEDO = mix(color, mist, haze * clear_surface);
	ALPHA = 1.0;
}
