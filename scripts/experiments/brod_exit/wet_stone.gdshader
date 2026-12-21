shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 moon_direction;
uniform vec4 moon_color : source_color;
uniform float cold = 1.0;
uniform vec3 lantern_position;
uniform vec4 lantern_color : source_color;
uniform float lamp_wetness = 1.0;
uniform vec3 ink_position;
uniform float magic = 0.0;
uniform float wetness_strength = 1.0;
uniform float reflection_strength = 1.0;
uniform float ambient_contact = .85;
uniform vec4 stains[4];
uniform float corruption_range = 1.25;
uniform float corruption_strength = .65;
uniform int corruption_count = 5;
varying vec3 world_position;
varying vec3 stone_color;
varying float top_face;
varying vec2 block_uv;

#include "res://scripts/experiments/brod_exit/street_light.gdshaderinc"

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stone_color = COLOR.rgb;
	top_face = NORMAL.y;
	block_uv = UV;
}

void fragment() {
	vec2 p = world_position.xz;
	float broad = street_noise(p * 4.1 + world_position.y * 1.83);
	vec3 sandstone = street_relief(p * 18.0 + world_position.y * vec2(5.3, -6.3));
	float grit = street_noise(p * 38.0 + world_position.y * vec2(9.2, 11.6));
	float relief = sandstone.x * .73 + grit * .27;
	float top_mask = smoothstep(-.05, .70, top_face);
	vec2 edge = min(block_uv, 1.0 - block_uv);
	float seam = smoothstep(.028, .38, min(edge.x, edge.y));
	float damp = clamp(smoothstep(.34, .78, street_noise(p * .61) * .56
		+ street_noise(p * 2.4) * .27 + relief * .17) * wetness_strength, 0.0, 1.0);
	float green = smoothstep(.66, .90, street_noise(p * 8.0)) * (1.0 - seam) * (1.0 - damp * .54);
	vec3 stone = mix(vec3(.105, .112, .135), vec3(.34, .32, .32), broad * .64 + relief * .36);
	stone *= mix(vec3(.74), stone_color * 1.25, .6) * mix(.76, 1.1, top_mask);
	stone = mix(stone, vec3(.080, .103, .061), green * .77);
	ALBEDO = stone * (1.0 - damp * .30) * mix(1.0 - ambient_contact * .32, 1.0, seam);
	AO = mix(1.0, mix(.70, 1.0, seam), min(ambient_contact, 1.0));
	AO_LIGHT_AFFECT = .58;
	float wetness = damp * mix(.62, 1.0, top_mask);
	ROUGHNESS = mix(.91, .27 + relief * .13, wetness);
	SPECULAR = mix(.26, .83, wetness) * reflection_strength;
	vec3 normal_delta = vec3(sandstone.y, 0.0, sandstone.z);
	NORMAL = normalize(NORMAL - mat3(VIEW_MATRIX) * normal_delta * mix(.23, .14, damp));

	// The engine's BRDF receives directional and local light with shadow attenuation.
	// The narrow emissive spill is reserved for ink embedded in the surface.
	float stain = 0.0;
	for (int i = 0; i < 4; i++) {
		stain += deposited_ink(world_position, stains[i]);
	}
	float trace = 0.0;
	if (abs(p.x) > 4.2 && corruption_strength > .01) {
		trace = corruption_spill(world_position, corruption_range, corruption_count) * corruption_strength;
	}
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world_position);
	vec3 to_lamp = lantern_position - world_position;
	vec3 to_ink = ink_position - world_position;
	float silver = pow(max(dot(n, normalize(eye + moon_direction)), 0.0), mix(11.0, 29.0, damp));
	silver *= smoothstep(.49, .85, grit) * smoothstep(.24, .69, damp) * cold;
	if (silver > .004) {
		silver *= street_moon_visibility(world_position + n * .02, moon_direction);
	}
	float lamp_patch = street_lantern_footprint(world_position, lantern_position);
	float lamp_angle = max(dot(n, normalize(eye + normalize(to_lamp))), 0.0);
	float gold = (pow(lamp_angle, 10.0) * .64 + pow(lamp_angle, 28.0) * .38)
		* lamp_wetness * lamp_patch * (.14 + smoothstep(.34, .86, grit) * .86);
	float purple = pow(max(dot(n, normalize(eye + normalize(to_ink))), 0.0), 15.0);
	purple *= magic * exp(-length(to_ink.xz * vec2(.88, .61))) * (.35 + grit * .65);
	EMISSION = vec3(.48, .029, .40) * (stain * .11 + trace * .095) * (.28 + damp * .72);
	EMISSION += lantern_color.rgb * lamp_patch * lamp_wetness * top_mask * (.007 + .022 * seam)
		* mix(.56, 1.0, broad);
	EMISSION += (moon_color.rgb * silver * 1.15 + lantern_color.rgb * gold * mix(.74, 1.17, seam)
		+ vec3(.65, .025, .48) * purple * .63) * reflection_strength * wetness * top_mask;
	float lit = exp(-abs(p.x - .49*(p.y+26.) - .28)*.78);
	vec2 ripple = to_ink.xz * vec2(.93,.51);
	float broken = wetness*top_mask*(.25+.75*seam)*(.27+.73*grit)*reflection_strength;
	EMISSION += broken*(moon_color.rgb*lit*cold*.25 + lantern_color.rgb*gold*.8
		+ vec3(.58,.038,.52)*magic*exp(-dot(ripple,ripple)*.39));
	float bank_shade = .45*smoothstep(4.45,6.42,abs(world_position.x-.35));
	ALBEDO *= 1.-bank_shade;
	EMISSION *= 1.-bank_shade*.61;
}
