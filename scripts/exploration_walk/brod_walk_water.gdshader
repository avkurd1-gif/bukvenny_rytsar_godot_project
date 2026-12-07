shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D reflection_view : source_color, filter_linear;
uniform vec3 lantern_position;
uniform float reflection_strength = 1.0;
uniform float lantern_energy = 1.0;
uniform bool diorama_water = false;
uniform vec3 ink_position;
uniform float ink_energy = 1.0;
uniform float moon_energy = 1.0;
uniform bool ink = false;
uniform vec2 step_uv = vec2(-1.0);
uniform float step_age = 1.0;
uniform float seed = 0.0;
varying vec3 world;

#include "res://scripts/exploration_walk/lake_water_surface.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 shore = (UV - vec2(.5)) * vec2(128.0 / 56.0, 128.0 / 53.0);
	float angle = atan(shore.y, shore.x);
	float boundary = 1.0 + .13 * sin(angle * 3.0) + .09 * cos(angle * 7.0) + .035 * sin(angle * 13.0);
	if (diorama_water) {
		boundary += (lake_noise(world.xz * 6.7) - .5) * .22;
	}
	float distance_to_bank = length(shore) / boundary;
	if (distance_to_bank > 1.0) { discard; }
	vec2 pixel = floor(world.xz * 29.0) / 29.0;
	float chop, fine, ripple;
	lake_wave(pixel, chop, fine, ripple);
	float depth = lake_noise(pixel * vec2(.64, .82));
	float grain = lake_noise(pixel * vec2(6.4, 9.4));
	vec3 normal = normalize(vec3((chop - .5) * .11, 1.0, (fine - .5) * .11));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
	float fresnel = pow(1.0 - clamp(dot(to_eye, normal), 0.0, 1.0), 3.0);
	vec3 base = lake_water_color(depth, grain, ripple);
	base += vec3(.43, .53, .77) * ripple * (.18 + fresnel * .42);
	if (ink) {
		base = mix(base, vec3(.051, .016, .080) + ripple * vec3(.28, .059, .34), .72);
	} else {
		vec2 mirrored = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
		vec4 reflection = texture(reflection_view, mirrored + (vec2(chop, fine) - .5) * .009);
		vec3 frontage = reflection.rgb * vec3(.74, .89, 1.14) + vec3(.012, .022, .046);
		base = mix(base, frontage, reflection.a * (.23 + .30 * fresnel) * reflection_strength);
	}
	vec3 to_lamp = lantern_position - world;
	float specular = max(dot(reflect(-normalize(to_lamp), normal), to_eye), 0.0);
	float lamp = pow(specular, 18.0) * .56 + pow(specular, 97.0) * .82;
	float bands = lake_noise(pixel * vec2(22.0, 3.6) + vec2(TIME * .85, seed));
	base += vec3(1.0, .61, .26) * lamp * lantern_energy * reflection_strength * (.38 + bands * .62) / (1.0 + .044 * dot(to_lamp, to_lamp));
	if (diorama_water) {
		vec3 toward_ink = ink_position - world;
		float gloss = max(dot(reflect(-normalize(toward_ink), normal), to_eye), 0.0);
		float streak = pow(gloss, 9.0) * .38 + pow(gloss, 28.0) * .67;
		float attenuation = exp(-length(toward_ink.xz * vec2(.55, .28)));
		float ink_reflection = attenuation * (streak + lake_noise(pixel * vec2(26.0, 3.0)) * .15);
		float moon = pow(max(dot(reflect(-normalize(vec3(-.25, .48, -.82)), normal), to_eye), 0.0), 16.0);
		base *= vec3(.74, .67, .78);
		base += reflection_strength * (vec3(.69, .040, .41) * ink_reflection * ink_energy * (.40 + bands * .60)
			+ vec3(.24, .33, .54) * moon * moon_energy * (.42 + grain * .58) * .44);
	}
	vec2 landing = vec2(.28 * sin(seed + TIME * .37), .23 * cos(seed + TIME * .29));
	float spread = fract(TIME * .64 + seed);
	float rain = 1.0 - smoothstep(.016, .045, abs(length(shore - landing) - spread * .39));
	base += vec3(.17, .26, .39) * rain * (1.0 - spread) * .52;
	float ring = 1.0 - smoothstep(.019, .064, abs(length((UV - step_uv) * 2.0) - step_age * .67));
	base += vec3(.35, .51, .69) * ring * (1.0 - step_age);
	ALBEDO = mix(base, base * .66, smoothstep(.87, 1.0, distance_to_bank));
}
