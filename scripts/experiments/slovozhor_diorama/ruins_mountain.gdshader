shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://scripts/experiments/slovozhor_diorama/ruins_haze.gdshaderinc"

uniform vec4 slate : source_color = vec4(.12, .15, .20, 1.0);
uniform vec3 moon_direction = vec3(.29, .90, .33);
uniform float distance_fade = .45;
varying vec3 world;

float terrain_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(vec2(0), vec2(1), fract(p));
	float seed = dot(cell, vec2(139.7, 269.5));
	vec4 corners = fract(sin(seed + vec4(0, 139.7, 269.5, 409.2)) * 43758.54);
	return mix(mix(corners.x, corners.y, part.x), mix(corners.z, corners.w, part.x), part.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 facing = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	facing *= facing.y < 0.0 ? -1.0 : 1.0;
	float lit = smoothstep(.24, .97, dot(facing, moon_direction));
	float ridge = terrain_noise(world.xz * .19);
	float fault = terrain_noise(world.xz * .10 + vec2(world.y * .24, 0));
	float stratum = world.y * .81 + world.x * .21 + world.z * .14 + (fault - .50) * 1.57;
	float beds = smoothstep(.14, .42, fract(stratum)) * (1.0 - smoothstep(.57, .81, fract(stratum)));
	float fractures = terrain_noise(world.xz * .52 + world.y * vec2(.37, -.19));
	float talus = smoothstep(.18, .77, ridge * .57 + fractures * .43);
	float rock_face = smoothstep(.04, .56, 1.0 - facing.y);
	float shale = beds * rock_face * (.40 + fractures * .60);
	float crown = smoothstep(4.0,12.0,world.y+fractures*2.6);
	float silver = smoothstep(.32,.68,dot(facing,normalize(vec3(.72,.49,.43))) + .24*talus);
	vec3 stone = slate.rgb*(.25 + .20*talus + .57*lit - shale*.21);
	stone += vec3(.091,.123,.163) * silver * (.18+.82*crown) * (1.-.44*shale);
	float ledges = (1.0 - smoothstep(.07, .19, abs(fract(stratum) - .21))) * (rock_face * smoothstep(.26, .79, fractures));
	stone += vec3(.092, .110, .136) * lit * lit * (.24 + rock_face * .28 + ledges * .44) * (.46 + talus * .54);
	float valley_top = 3.9 + distance_fade * 2.9 + (ridge - .50) * 2.35;
	float valley = 1.0 - smoothstep(.10, valley_top, world.y);
	float air = clamp(.09 + distance_fade * .25 + valley * .47, 0.0, .72);
	float flake = terrain_noise(world.xz*1.24 + vec2(world.y*.82,world.x*.31));
	stone *= .85 + flake*.28 + ridge*.06;
	float frost = smoothstep(.60,.80,fractures*.69+ridge*.31+.21*crown);
	stone += vec3(.116,.141,.174)*frost*silver*smoothstep(.22,.96,crown);
	vec3 haze = mix(vec3(.272,.115,.194),vec3(.266,.246,.346),smoothstep(.0,7.,world.y));
	ALBEDO = mix(stone, haze, air);
}
