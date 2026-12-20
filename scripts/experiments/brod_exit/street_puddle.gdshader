shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D reflection_view : source_color, filter_linear, repeat_disable;
uniform vec3 moon_direction;
uniform vec4 moon_color : source_color = vec4(.65, .76, .94, 1.0);
uniform vec3 lantern_position;
uniform vec4 lantern_color : source_color = vec4(1.0, .66, .32, 1.0);
uniform float lantern_energy = 1.0;
uniform float lantern_range = 9.0;
uniform vec3 ink_position;
uniform float magic = 1.0;
uniform float ink_range = 4.8;
uniform float reflection_strength = 1.0;
uniform float glints = 1.0;
uniform float distortion = .75;
uniform bool ink = false;
uniform float seed = 0.0;
uniform vec2 step_uv = vec2(-1.0);
uniform float step_age = 1.0;
uniform vec4 stains[4];
varying vec3 world;

#include "res://scripts/exploration_walk/lake_water_surface.gdshaderinc"
#include "res://scripts/experiments/brod_exit/street_light.gdshaderinc"

float reflection_lobe(vec3 eye, vec3 normal, vec3 to_light, float width) {
	return pow(max(dot(normal, normalize(eye + normalize(to_light))), 0.0), width);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 shore = (UV - .5) * vec2(2.237, 2.418);
	float angle = atan(shore.y, shore.x);
	float boundary = 1.0 + .11 * sin(angle * 3.0 + seed) + .073 * cos(angle * 7.0 - seed);
	float grit = street_noise(world.xz * 19.0);
	float bank = length(shore) / (boundary + grit * .1);
	if (bank > 1.0) { discard; }

	vec2 pixel = floor(world.xz * 63.0) / 63.0;
	float chop, fine, small_wave;
	lake_wave(pixel, chop, fine, small_wave);
	float spread = fract(TIME * .28 + seed);
	float ring_dist = length(shore - vec2(.25 * sin(seed), .19 * cos(seed)));
	float ring = sin((ring_dist - spread * .61) * 112.0)
		* (1.0 - smoothstep(.015, .099, abs(ring_dist - spread * .61))) * sin(spread * 3.14159);
	vec2 step_delta = (UV - step_uv) * 2.0;
	float foot_ripple = (1.0 - smoothstep(.015, .055, abs(length(step_delta) - step_age * .51)))
		* (1.0 - step_age);
	vec2 wave = vec2(chop - .5 + ring * .15, fine - .5 + foot_ripple * .22);
	vec3 normal = normalize(vec3(wave.x * .113, 1.0, wave.y * .128));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	float fresnel = .035 + .965 * pow(1.0 - max(dot(eye, normal), 0.0), 4.0);
	float pool = 1.0 - smoothstep(.75, 1.0, bank);
	vec3 bed = mix(vec3(.052, .050, .056), vec3(.052, .092, .124), pool);
	bed *= mix(.72, 1.28, grit);
	bed = mix(bed, vec3(.052, .017, .057), .74 * float(ink));
	ALBEDO = bed * .60;
	NORMAL = normalize(mat3(VIEW_MATRIX) * normal);
	ROUGHNESS = mix(.37, .16, pool);
	SPECULAR = .43 * glints;

	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	vec3 mirror = texture(reflection_view, uv + vec2(wave.x, wave.y * .50) * distortion * .013).rgb;
	vec3 reflection = mix(bed, mirror * vec3(.76, .91, 1.06), min(reflection_strength, 1.5) * pool * (.22 + .59 * fresnel));
	reflection *= mix(1.0, .82, float(ink));
	reflection += vec3(.085, .155, .245) * pool * (.13 + .62 * fresnel)
		* (.29 + .71 * smoothstep(-.19, .26, wave.y)) * reflection_strength;
	float glitter = mix(.54, 1.22, grit);
	float lunar = reflection_lobe(eye, normal, moon_direction, 45.0);
	float visibility = lunar > .002 ? street_moon_visibility(world, moon_direction) : 0.0;
	vec3 to_lamp = lantern_position - world;
	float lamp_patch = street_lantern_footprint(world, lantern_position);
	float gold = (reflection_lobe(eye, normal, to_lamp, 27.0) + .36 * reflection_lobe(eye, normal, to_lamp, 8.0))
		* (1.0 - smoothstep(.85, lantern_range, length(to_lamp))) * lantern_energy * (.25 + lamp_patch);
	vec3 to_ink = ink_position - world;
	float purple = reflection_lobe(eye, normal, to_ink, 32.0)
		* (1.0 - smoothstep(.30, ink_range, length(to_ink))) * magic;
	float residue = 0.0;
	for (int i = 0; i < 4; i++) {
		residue += deposited_ink(world, stains[i]);
	}
	EMISSION = reflection + pool * (
		moon_color.rgb * lunar * visibility * .68 + lantern_color.rgb * gold * .69
		+ vec3(.71, .035, .59) * (purple * .55 + residue * .075)) * glints * glitter
		+ vec3(.13, .20, .25) * foot_ripple * pool * glints * .08;
}
