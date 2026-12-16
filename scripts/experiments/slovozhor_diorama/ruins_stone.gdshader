shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://scripts/experiments/library_diorama/lab_paving.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(.35, .37, .40, 1.0);
uniform bool paving = false;
uniform vec3 ink_position = vec3(0, .6, -6);
uniform float ink_light = 1.0;
uniform vec3 moon_direction = vec3(.29, .90, .33);
uniform float moon_reflection = 1.0;
varying vec3 world;
varying vec3 block_position;

float grain(vec2 p) {
	vec3 key = fract(vec3(p.xyx) * vec3(.1031, .11369, .13787));
	key += dot(key, key.yzx + 19.19);
	return fract((key.x + key.y) * key.z);
}

float infection_at(vec2 point) {
	// The mask selects affected areas. The seam profile below confines the emission to joints.
	float rim = smoothstep(.56, 1.08, max(abs(point.x) / 7.65, abs(point.y) / 5.54));
	float spread = .53 + .24 * sin(point.x * .72 + point.y * .36) * cos(point.y * .54 - .4)
		+ .19 * sin(point.x * .41 - point.y * .97 + 1.6) + .14 * rim;
	return smoothstep(.386, .606, spread);
}

float perimeter_shade(vec2 point) {
	float sides = smoothstep(5.4, 11.5, abs(point.x));
	float near = smoothstep(4.4, 8.3, point.y);
	float far = smoothstep(7.0, 13.3, -point.y) * .78;
	return max(sides, max(near, far));
}

float moon_pool(vec2 point) {
	vec2 a = (point - vec2(3.6, .9)) * vec2(.23, .42);
	vec2 b = (point - vec2(-3.7, -4.7)) * vec2(.27, .39);
	return max(exp(-dot(a, a)), exp(-dot(b, b)) * .65);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	block_position = VERTEX;
}

void fragment() {
	vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 pixel = floor(world * 61.0) / 61.0;
	vec2 surface = abs(normal_world.y) > .6 ? pixel.xz : vec2(pixel.x + pixel.z * .91, pixel.y);
	float salt = grain(floor(surface * 44.0));
	float chips = grain(floor(surface * 8.0));
	float wear = grain(floor(surface * 2.25));
	float scar = abs(sin(surface.x * 5.1 + surface.y * 4.7 + sin(surface.y * 7.7 + sin(surface.x * 2.1)) * 1.06));
	float fracture = (1.0 - smoothstep(.009, .083, scar)) * step(.61, wear);
	float ink = pow(max(1.0 - length((world - ink_position) * vec3(.80, 1.0, .72)) / 6.3, 0.0), 2.0);
	float perimeter = perimeter_shade(world.xz);
	float stone_light = mix(1.0, .47, perimeter);
	if (paving && normal_world.y > .72) {
		vec2 grid = lab_paving_grid(world.xz);
		vec2 local = fract(grid) - .5;
		vec2 seam = abs(local);
		vec2 tile_cell = floor(grid);
		float joint = max(seam.x, seam.y) + lab_paving_corner(seam);
		float tile = grain(tile_cell);
		float broken = grain(tile_cell + vec2(29, 17));
		float side_wear = smoothstep(3.0, 7.8, abs(world.x));
		vec2 broken_corner = vec2(tile > .5 ? 1.0 : -1.0, broken > .5 ? -1.0 : 1.0);
		float corner_loss = smoothstep(.925 - side_wear * .16, .995, broken)
			* smoothstep(.31, .76, dot(local, broken_corner) + (chips - .5) * .17);
		float chipped = smoothstep(.33, .50, joint) * smoothstep(.46, .93, chips);
		float border = joint + (grain(floor(surface * 24.0)) - .5) * .037 + chipped * .030 + corner_loss * .34;
		float face = 1.0 - smoothstep(.437, .504, border);
		float bevel = smoothstep(.327, .457, border) * face;
		float hollow = smoothstep(.446, .521, border);
		float split_axis = local.x * (broken_corner.x * .58) + local.y + sin(local.x * 17.0 + tile * 6.0) * .063;
		float slate_split = (1.0 - smoothstep(.012, .035 + corner_loss * .048, abs(split_axis)))
			* smoothstep(.84 - side_wear * .12, .94, broken);
		float color_band = .58 + tile * .29 + chips * .24 + salt * .10 + wear * .19;
		vec3 rock = stone_color.rgb * color_band * (1.0 - max(fracture * .30, slate_split * .56) * face);
		rock += vec3(.057, .065, .072) * bevel * (.30 + tile * .63);
		vec3 grit_in_joint = vec3(.021, .021, .024) * (.66 + chips * .68 + salt * .38);
		vec2 slope = pow(seam * 2.0, vec2(3.4)) * sign(local);
		vec2 grit = vec2(grain(floor(surface * 35.0) + 71.0) - .5, salt - .5) * .22;
		vec3 bevel_world = normalize(vec3(slope.x * .59 + grit.x, 1.0, slope.y * .52 + grit.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(mix(normal_world, bevel_world, face), 0.0)).xyz);
		ALBEDO = mix(grit_in_joint, rock, face) * stone_light;

		float stain = infection_at(world.xz);
		float broken_pulse = smoothstep(.21, .58, chips * .49 + wear * .51);
		float pulse = .83 + .17 * sin(TIME * 1.35 + world.x * 3.8 - world.z * 2.25);
		float liquid = smoothstep(.479, .530, border) * smoothstep(.442, .512, joint) * stain * broken_pulse;
		float reflected = bevel * stain * mix(.55, .81, perimeter);
		ALBEDO += vec3(.125, .019, .027) * reflected;
		AO = mix(.94 - chipped * .12, .46, hollow);
		float polished_grain = smoothstep(.31, .81, chips * .52 + salt * .48);
		ROUGHNESS = mix(.96, mix(.73, .52, polished_grain * (.30 + bevel)), face) - liquid * .10;
		SPECULAR = mix(.08, .42, face) * mix(1.0, .70, perimeter);
		EMISSION = vec3(.94, .031, .092) * liquid * pulse * 1.12;
		EMISSION += vec3(.29, .018, .035) * reflected;
		EMISSION += vec3(.23, .017, .025) * ink * ink_light * (.12 + bevel * .27);

		vec3 view_direction = normalize(CAMERA_POSITION_WORLD - world);
		vec3 halfway = normalize(view_direction + moon_direction);
		float lobe = pow(max(dot(bevel_world, halfway), 0.0), 8.0);
		float facet = face * (.15 + polished_grain * .74) * (.40 + bevel * .63);
		float sheen = (.38 + moon_pool(world.xz) * .62) * lobe * facet * moon_reflection;
		EMISSION += vec3(.17, .24, .33) * sheen * mix(1.0, .36, perimeter);
	} else {
		float shade = .63 + salt * .16 + chips * .18 + wear * .33 - fracture * .24;
		float outcrop = smoothstep(.23, .49, max(abs(block_position.x), abs(block_position.z)));
		float upper = smoothstep(.02, .38, block_position.y);
		float grain_polish = smoothstep(.27, .73, chips * .60 + salt * .40);
		float light_facing = smoothstep(.18, .90, dot(normal_world, moon_direction));
		vec3 viewer = normalize(CAMERA_POSITION_WORLD - world);
		vec3 half_vector = normalize(viewer + moon_direction);
		float broad = pow(max(dot(normal_world, half_vector), 0.0), 5.7);
		float edge_lit = upper * outcrop * grain_polish * light_facing;
		float moon_falloff = smoothstep(.075, .37, world.y) * (1.0 - smoothstep(13.0, 34.0, -world.z));
		float gloss = moon_falloff * (edge_lit * .93 + broad * light_facing * grain_polish * .20);
		ALBEDO = stone_color.rgb * shade * stone_light;
		ROUGHNESS = clamp(.81 + wear * .16 - salt * .13 - gloss * .20, .58, .97);
		SPECULAR = .21 * stone_light + gloss * .23;
		NORMAL_MAP = vec3(.5 + (salt - .5) * .30, .5 + (chips - .5) * .28, 1.0);
		NORMAL_MAP_DEPTH = .58;
		AO = mix(.83 + chips * .17, .53, fracture * .70);
		EMISSION = vec3(.28, .023, .030) * ink * ink_light * (.10 + .18 * fracture);
		EMISSION += vec3(.17, .235, .32) * gloss * moon_reflection;
	}
}
