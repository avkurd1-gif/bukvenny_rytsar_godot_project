shader_type spatial;
render_mode unshaded, cull_disabled;

varying vec2 basin;
uniform float ink_presence = 1.0;
uniform bool miniature = false;
uniform bool stone_microrelief = true;
uniform vec3 shore_light;
uniform vec3 far_light;
uniform float cold_light = 1.0;
uniform float warm_light = 1.0;
uniform float reflection_strength = 1.0;
uniform sampler2D bed_map : filter_linear, repeat_disable;
uniform vec4 bed_bounds = vec4(-17.0, -25.0, 34.0, 39.0);
uniform sampler2D knight_art : source_color, filter_linear, repeat_disable;
uniform sampler2D ink_art : filter_linear, repeat_disable;
uniform vec4 knight_cell;
uniform vec3 knight_center;
uniform vec3 knight_right;
uniform vec3 knight_up;
uniform vec2 knight_extent = vec2(2.34);
uniform vec2 knight_feet;
uniform vec4 foot_ripples[2];
uniform vec3 ink_center = vec3(0.0, 1.69, -4.1);
uniform vec2 ink_extent = vec2(7.424, 6.612);
uniform vec3 camera_right = vec3(1., 0., 0.);
uniform vec3 moon_direction = vec3(-.32, .62, -.71);

#include "res://scripts/exploration_walk/lake_water_surface.gdshaderinc"
vec4 reflected_actor(sampler2D art, vec4 cell, vec3 origin, vec3 ray, vec3 center,
		vec3 right, vec3 up, vec2 extent) {
	vec3 facing = cross(right, up);
	float cosine = dot(ray, facing);
	if (abs(cosine) < .025) {
		return vec4(0.0);
	}
	float travel = dot(center - origin, facing) / cosine;
	if (travel <= 0.0 || travel > 14.0) {
		return vec4(0.0);
	}
	vec3 offset = origin + ray * travel - center;
	vec2 uv = vec2(dot(offset, right), -dot(offset, up)) / extent + .5;
	if (any(lessThan(uv, vec2(.003))) || any(greaterThan(uv, vec2(.997)))) {
		return vec4(0.0);
	}
	vec4 sample_color = texture(art, cell.xy + uv * cell.zw);
	// A reflected point higher up a figure is seen farther from the waterline.
	sample_color.a *= smoothstep(.03, .76, uv.y) * (1.0 - smoothstep(7.0, 14.0, travel));
	return sample_color;
}

float ripple_band(float distance_to_source, float phase, float reach, float width) {
	float radius = mix(.13, reach, phase);
	float soft_edge = 1.0 - smoothstep(width * .32, width, abs(distance_to_source - radius));
	return soft_edge * (1.0 - smoothstep(.30, 1.0, phase));
}

void vertex() {
	basin = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float lantern_glint(vec2 p, vec3 lantern, vec3 eye, vec3 wave_normal, float chop) {
	vec3 ray = lantern - vec3(p.x, 0.0, p.y);
	float mirror = max(dot(reflect(-normalize(ray), wave_normal), eye), 0.0);
	float glint = pow(mirror, 19.0) * .46 + pow(mirror, 68.0) * .88;
	float wake = exp(-length((p - lantern.xz - vec2(0, 1.41)) * vec2(1.65, .52)));
	float broken = smoothstep(.40, .79, chop);
	return (glint + wake * .31) * (.17 + broken * .83) / (1.0 + .11 * dot(ray, ray));
}

vec3 miniature_surface(vec2 p, vec3 eye) {
	float wash = lake_noise(p * vec2(.58, .69));
	float flecks = lake_noise(p * vec2(5.2, 8.3));
	float chop, fine, ripple;
	lake_wave(p, chop, fine, ripple);
	vec2 ink_feet = ink_center.xz;
	float d_ink = length(p - ink_feet);
	float d_feet = length(p - knight_feet);
	float boots = ripple_band(d_feet, fract(TIME * .88), 1.04, .068) * .40;
	for (int i = 0; i < 2; i++) {
		float age = foot_ripples[i].z;
		float dist = length(p - foot_ripples[i].xy);
		boots += ripple_band(dist, clamp(age, 0.0, 1.0), 1.52, .073) * foot_ripples[i].w;
	}
	float ink_rings = (ripple_band(d_ink, fract(TIME * .37), 3.45, .13)
		+ ripple_band(d_ink, fract(TIME * .37 + .48), 3.45, .105) * .53) * ink_presence;
	float disturbance = min(boots + ink_rings * .49, 1.0);

	// The bed uses the height of the existing stones and a refracted read in
	// world space. This preserves opaque water depth for the optical pass.
	float shore = smoothstep(4.0, 11.9, abs(p.x) + max(p.y - 4.0, 0.0) * .8);
	float depth_guess = mix(.78 + wash * .53, .15 + wash * .36, shore);
	vec2 refracted = p - eye.xz * depth_guess * .28 + vec2(chop - .5, fine - .5) * .14;
	vec2 bed_uv = (refracted - bed_bounds.xy) / bed_bounds.zw;
	float in_bed = step(0.0, bed_uv.x) * step(0.0, bed_uv.y)
		* step(bed_uv.x, 1.0) * step(bed_uv.y, 1.0);
	vec3 stone = texture(bed_map, bed_uv).rgb * in_bed;
	float exposed = smoothstep(.015, .18, stone.r) * smoothstep(.01, .42, stone.b);
	float column = mix(depth_guess, max(1.0 - stone.r * 1.25, .055), exposed);
	float relief = 0.0;
	if (stone_microrelief && exposed > .01) {
		relief = clamp((stone.r - texture(bed_map, bed_uv + vec2(-.0038, -.0045)).r) * 2.4, -.35, .50);
	}
	vec3 gravel = mix(vec3(.066, .080, .098), vec3(.136, .148, .155), flecks * .72 + wash * .28);
	vec3 rock = mix(vec3(.111, .133, .157), vec3(.247, .254, .275), stone.g);
	rock *= 1.02 + relief * 1.25 + flecks * .16;
	vec3 floor_light = mix(gravel, rock, exposed);
	vec3 absorption = exp(-column * vec3(2.40, 1.52, 1.18) / max(.44, eye.y));
	vec3 water_body = mix(vec3(.054, .073, .105), vec3(.101, .125, .168), wash);
	vec3 color = floor_light * absorption + water_body * (1.0 - absorption);
	color += vec3(.050, .071, .106) * ripple * (.72 + shore * .28);

	// Smooth water reflects low-frequency light. Disturbed patches break the
	// highlight into short streaks without painting the whole basin silver.
	float roughness = clamp(.20 + wash * .35 + fine * .15 + disturbance * .28 - shore * .13, .15, .81);
	vec3 n = normalize(vec3((chop - .5) * (.09 + roughness * .17),
		1.0, (fine - .5) * (.068 + roughness * .19)));
	float fresnel = .045 + .77 * pow(1.0 - clamp(dot(eye, n), 0.0, 1.0), 4.0);
	vec3 ray = reflect(-eye, n);
	float sheen = pow(max(dot(ray, moon_direction), 0.0), mix(51.0, 13.0, roughness));
	float drift = p.x + 5.1 - p.y * .24 + (chop - .5) * 1.63;
	float silver = exp(-abs(drift) * (.50 + roughness * .42))
		* smoothstep(.40, .80, chop + ripple * .13) * (.61 + fine * .39);
	vec3 sky = vec3(.087, .108, .166) + vec3(.020, .025, .049) * wash;
	color = mix(color, sky, fresnel * (.54 + reflection_strength * .30));
	color += vec3(.32, .38, .50) * (silver * (.68 - roughness * .20) + sheen * .075)
		* cold_light * reflection_strength;
	float lanterns = lantern_glint(p, shore_light, eye, n, chop)
		+ lantern_glint(p, far_light, eye, n, chop) * .63;
	color += vec3(.66, .32, .12) * lanterns * warm_light * reflection_strength;

	float ink_spill = exp(-d_ink * .57) * ink_presence;
	color += ink_spill * vec3(.103, .023, .10) * (.76 + chop * .24);
	color += ink_rings * (.34 + fine * .66) * vec3(.118, .031, .118);
	color += boots * (.33 + fine * .67) * vec3(.095, .124, .165);
	vec2 near_boots = (p - knight_feet) * vec2(2.1, 2.9);
	color *= 1.0 - .47 * exp(-dot(near_boots, near_boots) * 1.62);

	if (reflection_strength > .01 && (d_feet < 5.0 || d_ink < 7.0)) {
		vec3 sample_at = vec3(p.x, .006, p.y);
		vec3 mirror = normalize(vec3(ray.x + (fine - .5) * .029, ray.y,
			ray.z + (chop - .5) * .046));
		float breakup = (1.0 - roughness * .68) * (.38 + .62 * smoothstep(.19, .79, chop));
		if (d_feet < 5.0) {
			vec4 reflected = reflected_actor(knight_art, knight_cell, sample_at, mirror,
				knight_center, knight_right, knight_up, knight_extent);
			color += reflected.rgb * reflected.a * reflection_strength * breakup * .225
				* vec3(.63, .76, .93);
		}
		if (d_ink < 7.0) {
			vec4 reflected = reflected_actor(ink_art, vec4(0.0, 0.0, 1.0, 1.0), sample_at,
				mirror, ink_center, camera_right, vec3(0.0, 1.0, 0.0), ink_extent);
			color += reflected.rgb * reflected.a * ink_presence * reflection_strength * breakup * .55
				* vec3(.91, .57, .88);
		}
	}
	return color;
}

void fragment() {
	if (miniature) {
		vec3 eye = normalize(CAMERA_POSITION_WORLD - vec3(basin.x, 0.0, basin.y));
		ALBEDO = miniature_surface(basin, eye);
	} else {
		vec2 p = floor(basin * 29.0) / 29.0;
		float grain = lake_noise(p * vec2(6.4, 9.4));
		float depth = lake_noise(p * vec2(.64, .82));
		float chop, fine, ripple;
		lake_wave(p, chop, fine, ripple);

		vec3 color = lake_water_color(depth, grain, ripple);
		float silt = smoothstep(3.5, 7.8, p.y + lake_noise(p * .62) * 1.3);
		color = mix(color, color * vec3(1.20, 1.16, .98) + grain * vec3(.031, .038, .032), silt);

		float shimmer = abs(p.x + 6.35 - p.y * .24 + (chop - .5) * 2.1 + sin(p.y * .61 + TIME * .54) * .27);
		float reflected = exp(-shimmer * (.75 + max(-p.y, 0.0) * .028))
			* smoothstep(.37, .85, ripple + fine * .22) * (1.0 - silt * .76);
		color += reflected * vec3(.43, .53, .77);
		float violet = exp(-length((p - vec2(0.0, -4.1)) * vec2(.27, .78)));
		color += violet * (smoothstep(.46, .76, chop) * .62 + .14) * vec3(.21, .045, .28) * ink_presence;

		ALBEDO = color;
	}
}
