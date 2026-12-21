shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/experiments/library_diorama/library_window_light.gdshaderinc"
#include "res://scripts/experiments/library_diorama/alchemy_light.gdshaderinc"
#include "res://scripts/experiments/library_diorama/lab_paving.gdshaderinc"

uniform bool floor_stones = false;
uniform float candlelight = 1.0;
uniform float ink_light = 1.0;
uniform bool laboratory = false;
uniform float ritual_light = 1.0;
uniform vec3 ritual_book;
uniform vec3 ink_position = vec3(0, .35, -3.4);
uniform sampler2D knight_art : filter_linear, repeat_disable;
uniform vec4 knight_cell;
uniform vec3 knight_feet;
uniform vec3 actor_right = vec3(1.0, 0.0, 0.0);
uniform vec2 knight_extent = vec2(2.432);
uniform vec2 knight_anchor = vec2(.5, .9375);
uniform sampler2D spider_art : filter_linear, repeat_disable;
uniform vec4 spider_cell;
uniform vec3 spider_feet;
uniform vec2 spider_extent = vec2(6.272);
uniform vec2 spider_anchor = vec2(.5, .8984375);
uniform float spider_shadow_strength = 0.0;
uniform int shadow_quality = 1;
varying vec3 world;

float silhouette(sampler2D art, vec4 cell, vec2 uv) {
	vec2 inside = step(vec2(.004), uv) * (1.0 - step(vec2(.996), uv));
	return texture(art, cell.xy + clamp(uv, vec2(.004), vec2(.996)) * cell.zw).a
		* inside.x * inside.y;
}

float actor_shadow(sampler2D art, vec4 cell, vec3 origin, vec3 feet, vec2 extent, vec2 anchor) {
	vec3 shadow_ray = vec3(.37,-1.43,.57);
	vec3 facing = cross(actor_right, vec3(0.0, 1.0, 0.0));
	float align = dot(shadow_ray, facing);
	if (abs(align) < .02) {
		return 0.0;
	}
	float depth = dot(origin - feet, facing) / align;
	float reach = extent.y * anchor.y / max(-shadow_ray.y, .01);
	if (depth < 0.0 || depth > reach) {
		return 0.0;
	}
	vec3 point = origin - shadow_ray * depth - feet;
	vec2 uv = anchor + vec2(dot(point, actor_right), -point.y) / extent;
	if (any(lessThan(uv, vec2(-.08))) || any(greaterThan(uv, vec2(1.08)))) {
		return 0.0;
	}
	float softening = smoothstep(0.0, reach, depth);
	float spread = mix(.010, .037, softening);
	spread *= shadow_quality == 1 ? 1.0 : .57;
	vec2 blur = vec2(spread, spread * .67);
	float mask = silhouette(art, cell, uv) * .40;
	mask += (silhouette(art, cell, uv + blur) + silhouette(art, cell, uv - blur)) * .15;
	vec2 other = vec2(-blur.x, blur.y);
	mask += (silhouette(art, cell, uv + other) + silhouette(art, cell, uv - other)) * .15;
	return mask * mix(.88, .53, softening);
}

float spider_body_occlusion(vec2 ground) {
	vec2 along = normalize(moon_ray.xz);
	vec2 across = vec2(along.y, -along.x);
	vec2 offset = ground - spider_feet.xz - along * .72;
	vec2 footprint = vec2(dot(offset, across), dot(offset, along)) / (spider_extent * vec2(.27, .33));
	return (1.0 - smoothstep(.32, 1.0, length(footprint))) * spider_shadow_strength;
}

float grain_at(vec2 p) {
	vec3 key = fract(vec3(p.xyx) * vec3(.1031, .11369, .13787));
	key += dot(key, key.yzx + 19.19);
	return fract((key.x + key.y) * key.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 position = floor(world * 61.0) / 61.0;
	vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool tread = laboratory && abs(normal_world.y) > .75;
	vec2 surface = floor_stones || tread ? position.xz : vec2(position.x + position.z * step(abs(normal_world.z), .35), position.y);
	vec2 grid = surface / (floor_stones || tread ? vec2(.62,.54) : vec2(.72,.38));
	if (laboratory && floor_stones) {
		grid = lab_paving_grid(surface);
	} else {
		grid = grid + vec2(sin(grid.y * 6.8), sin(grid.x * 8.3)) * .031;
		grid.x += .5 * mod(floor(grid.y), 2.0);
	}
	vec2 tile = floor(grid);
	float variation = grain_at(tile);
	vec2 seam = abs(fract(grid) - .5);
	float border = max(seam.x, seam.y) + (grain_at(floor(surface * 24.0)) - .5) * .037;
	if (laboratory) {
		border += lab_paving_corner(seam);
	}
	float edge = 1.0 - smoothstep(laboratory ? .452 : .429, .493, border);
	float bevel = smoothstep(.33, .455, border) * edge;
	float pitting = grain_at(floor(surface * 48.0)) * .34 + grain_at(floor(surface * 15.0)) * .66;
	float crack = smoothstep(.006, .025, abs(fract(grid.x + variation + .16 * sin(grid.y * 24.0)) - .47));
	vec3 stone = mix(vec3(.060,.064,.112), vec3(.155,.137,.199), variation);
	if (laboratory) {
		stone = mix(vec3(.063,.050,.095), vec3(.178,.151,.208), variation);
	}
	float slab = smoothstep(.18, .83, fract(grid.x) * .57 + fract(grid.y) * .43);
	stone *= (laboratory ? mix(.70, 1.19, pitting) : mix(.64, 1.31, pitting)) *
		mix(.75, 1.0, mix(1.0, crack, step(.85, variation)));
	stone += vec3(.055,.058,.086) * bevel * slab;
	ALBEDO = mix(vec3(.021,.017,.031), stone, edge);
	ROUGHNESS = mix(.91, mix(.32, .78, pitting), edge);
	SPECULAR = mix(.12,.58,edge);
	vec3 chipped_normal = normal_world;
	float polished = 0.0;
	{
		vec3 tangent = abs(normal_world.y) > .75 ? vec3(1.0,0.0,0.0) : normalize(cross(vec3(0,1,0), normal_world));
		vec3 bitangent = cross(tangent, normal_world);
		vec2 shoulder = smoothstep(vec2(.26), vec2(.492), seam) * sign(fract(grid) - .5);
		chipped_normal = normalize(normal_world + shoulder.x * tangent * .48 + shoulder.y * bitangent * .45);
		float fleck = grain_at(floor(surface * 32.0) + tile);
		polished = edge * (bevel * (.27 + slab * .46) + smoothstep(.54,.96,pitting) * (.22 + fleck * .56));
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*mix(normal_world,chipped_normal,.69));
	float moon = window_moonlight(world);
	if (!floor_stones) {
		float incidence = max(dot(normal_world, -normalize(moon_ray)), 0.0);
		EMISSION = ALBEDO * vec3(.34, .56, 1.05) * moon * incidence + ALBEDO*vec3(.19,.21,.34)*(.86+bevel);
		if (laboratory) {
			vec3 observer = normalize(CAMERA_POSITION_WORLD - world);
			vec3 torch = lab_light(world, chipped_normal);
			vec3 sheen = lab_stone_sheen(world, chipped_normal, observer, 21.0);
			float recess = 1.-.62*smoothstep(9.57,14.18,-world.z);
			float loft = 1.-.47*smoothstep(3.0,7.2,world.y);
			ALBEDO *= recess*loft;
			float gleam = max(dot(chipped_normal,normalize(vec3(.39,.75,.32))),0.);
			EMISSION = ALBEDO*vec3(.119,.112,.175)*(.91+.72*gleam)
				+ ritual_light * recess * loft * (torch * edge * (.29 + bevel*.94 + pitting*.29)
				+ sheen*polished*1.93 + vec3(.044,.045,.112)*gleam*bevel);
			float bounce = exp(-.043*pow(abs(world.y-4.12),2.))*(.7+.3*cos(world.x*1.41));
			EMISSION += edge*vec3(.132,.082,.201)*(.52+bevel*.86+pitting*.44)
				* smoothstep(7.25,10.,-world.z)*(.35+bounce)*(.52+.48*recess);
			ROUGHNESS = .86;
		}
	}
	if (floor_stones) {
		vec2 view_dir = normalize((CAMERA_POSITION_WORLD - world).xz);
		float body = spider_body_occlusion(world.xz);
		float shadow = 0.;
		if (shadow_quality > 0) {
			shadow = actor_shadow(knight_art, knight_cell, world, knight_feet, knight_extent, knight_anchor);
			if (spider_shadow_strength > .01) {
				float spider_shadow = actor_shadow(spider_art, spider_cell, world, spider_feet, spider_extent, spider_anchor);
				shadow = max(shadow, spider_shadow * spider_shadow_strength);
			}
			moon *= (1.0 - shadow) * (1.0 - body * .36);
		}
		float glint = smoothstep(.44,.94,pitting) * (.37 + .63 * abs(view_dir.y)) + bevel * slab * .57;
		vec2 warmth = position.xz - vec2(-5.65,6.04);
		float amber = exp(-dot(warmth * vec2(.81,.50), warmth * vec2(.81,.50)));
		warmth = position.xz - vec2(5.9,5.96);
		amber += exp(-dot(warmth * vec2(.81,.48), warmth * vec2(.81,.48)));
		vec2 ink = (world.xz - ink_position.xz) * vec2(.43,.48);
		float stain = exp(-dot(ink,ink)) * (1.0 - body * .94);
		ALBEDO *= 1.0 - body * .74;
		SPECULAR *= 1.0 - body * .62;
		vec3 bounced_moon = ALBEDO * vec3(.32,.43,.66) * moonlight;
		EMISSION = bounced_moon + edge * (vec3(.22,.37,.62) * moon * (.54 + glint * .77) +
			vec3(.63,.24,.051) * amber * (.30 + glint * .78) * candlelight +
			vec3(.23,.023,.31) * stain * (.22 + glint * .65) * ink_light);
		if (laboratory) {
			ROUGHNESS = mix(.94, .72, edge * glint);
			SPECULAR = mix(.10, .31, edge * glint);
			vec3 observer = normalize(CAMERA_POSITION_WORLD - world);
			vec3 indirect = lab_light(world, chipped_normal);
			vec3 sheen = lab_stone_sheen(world, chipped_normal, observer, 23.0);
			float book_spill = lab_pool(world, ritual_book, 6.8, normal_world);
			indirect += vec3(.26,.060,.39) * book_spill;
			vec3 fill = vec3(.064,.061,.084) * (.68 + variation * .30 + pitting * .30);
			EMISSION = ALBEDO * vec3(.16,.145,.20) + edge *
				(fill + indirect * ritual_light * (.30 + glint * .63) +
				 vec3(.31,.038,.43) * stain * (.22 + glint * .50) * ink_light);
			vec3 patina = lab_floor_patina(world.xz);
			EMISSION += (sheen * 2.93 + patina * 1.34) * polished * ritual_light;
			vec2 beam = world.xz * vec2(.37,.13);
			float pool = exp(-dot(beam,beam)) * edge;
			EMISSION += vec3(.189,.178,.331)*pool*ritual_light*(.56+.44*glint+.8*polished);
		} else {
			vec2 quadrant = vec2(abs(world.x),world.z);
			float shelf = smoothstep(6.15,9.1,quadrant.x);
			EMISSION *= 1.-.69*shelf;
		}
		float rim_dark = smoothstep(5.82,9.01,abs(world.x));
		float under = smoothstep(5.6,7.45,world.z)*smoothstep(3.,5.8,abs(world.x));
		float shade = 1.-.34*rim_dark-.39*under;
		ALBEDO *= shade;
		EMISSION *= shade;
		ALBEDO *= 1.-shadow*.78;
		EMISSION *= 1.-shadow*.71;
		SPECULAR *= 1.-shadow*.75;
	}
}
