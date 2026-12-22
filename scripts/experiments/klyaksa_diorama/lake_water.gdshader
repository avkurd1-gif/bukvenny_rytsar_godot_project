shader_type spatial;
render_mode unshaded, cull_disabled;

varying vec2 basin;
uniform float ink_presence = 1.0;
uniform bool jetty = false;
uniform bool miniature = false;
uniform bool stone_microrelief = true;
uniform vec3 shore_light;
uniform vec3 far_light;
uniform float cold_light = 1.0;
uniform float warm_light = 1.0;
uniform float reflection_strength = 1.0;
uniform float fixed_time = -1.0;
uniform sampler2D wave_normals : filter_linear_mipmap, repeat_enable;
uniform sampler2D bed_map : filter_linear, repeat_disable;
uniform vec4 bed_bounds = vec4(-17.0, -25.0, 34.0, 39.0);
uniform sampler2D knight_art : source_color, filter_linear, repeat_disable;
uniform sampler2D ink_art : filter_linear, repeat_disable;
uniform vec4 knight_cell;
uniform vec3 knight_center;
uniform vec3 knight_right;
uniform vec2 knight_extent = vec2(2.34);
uniform vec2 knight_feet;
uniform int knight_shadow_quality = 1;
uniform vec4 foot_ripples[2];
uniform vec3 ink_center = vec3(0.0, 1.69, -4.1);
uniform vec2 ink_extent = vec2(7.424, 6.612);
uniform vec3 camera_right = vec3(1., 0., 0.);
uniform vec3 moon_direction = vec3(-.32, .62, -.71);

#include "res://scripts/exploration_walk/lake_water_surface.gdshaderinc"
vec3 actor_projection(vec3 origin, vec3 ray, vec3 center,
		vec3 right, vec3 up, vec2 extent) {
	vec3 facing = cross(right, up);
	float cosine = dot(ray, facing);
	if (abs(cosine) < .025) {
		return vec3(-1.0);
	}
	float travel = dot(center - origin, facing) / cosine;
	vec3 offset = origin + ray * travel - center;
	vec2 uv = vec2(dot(offset, right), -dot(offset, up)) / extent + .5;
	return vec3(uv, travel);
}

vec4 reflected_actor(sampler2D art, vec4 cell, vec3 hit, float falloff) {
	if (hit.z <= 0.0 || hit.z > 14.0 || any(lessThan(hit.xy, vec2(.003))) || any(greaterThan(hit.xy, vec2(.997)))) {
		return vec4(0.0);
	}
	vec4 sample_color = texture(art, cell.xy + hit.xy * cell.zw);
	// A reflected point higher up a figure is seen farther from the waterline.
	sample_color.a *= smoothstep(.03, falloff, hit.y) * (1.0 - smoothstep(7.0, 14.0, hit.z));
	return sample_color;
}

float knight_alpha(vec2 uv) {
	vec2 inside = step(vec2(.004), uv) * (1.0 - step(vec2(.996), uv));
	return texture(knight_art, knight_cell.xy + clamp(uv, vec2(.004), vec2(.996)) * knight_cell.zw).a
		* inside.x * inside.y;
}

float knight_moon_shadow(vec3 origin) {
	vec3 hit = actor_projection(origin, moon_direction, knight_center, knight_right,
		vec3(0.0, 1.0, 0.0), knight_extent);
	if (hit.z <= 0.0 || hit.z > 20.0 || any(lessThan(hit.xy, vec2(-.12))) || any(greaterThan(hit.xy, vec2(1.12)))) {
		return 0.0;
	}
	float separation = smoothstep(.35, 15.0, hit.z);
	vec2 blur = mix(vec2(.010, .013), vec2(.083, .042), separation);
	blur *= knight_shadow_quality == 1 ? 1.0 : .67;
	float mask = knight_alpha(hit.xy) * .32;
	mask += (knight_alpha(hit.xy + blur) + knight_alpha(hit.xy - blur)) * .17;
	vec2 cross_blur = vec2(-blur.x, blur.y);
	mask += (knight_alpha(hit.xy + cross_blur) + knight_alpha(hit.xy - cross_blur)) * .17;
	return mask * (1.0 - smoothstep(5.5, 20.0, hit.z) * .91);
}

float lantern_glint(vec2 p, vec3 lantern, vec3 eye, vec3 wave_normal, float chop) {
	vec3 ray = lantern - vec3(p.x, 0.0, p.y);
	float mirror = max(dot(reflect(-normalize(ray), wave_normal), eye), 0.0);
	float glint = pow(mirror, 19.0) * .46 + pow(mirror, 68.0) * .88;
	float wake = exp(-length((p - lantern.xz - vec2(0, 1.41)) * vec2(1.65, .52)));
	float broken = smoothstep(.40, .79, chop);
	return (glint + wake * .31) * (.17 + broken * .83) / (1.0 + .11 * dot(ray, ray));
}

float wave_packet(float distance_to_source, float age, float speed, float width) {
	float ring = (distance_to_source - .12 - speed * age) / width;
	float envelope = exp2(-ring * ring * 2.8) * (1.0 - age) * (1.0 - age);
	return sin(ring * 3.1) * envelope;
}

vec2 surface_slope(vec2 p, float time) {
	// Two crossed, independently advected reads of the same tileable normal map.
	vec2 broad = vec2(dot(p, vec2(.93, .36)), dot(p, vec2(-.36, .93)));
	vec2 detail = vec2(dot(p, vec2(.49, -.87)), dot(p, vec2(.87, .49)));
	vec2 swell = texture(wave_normals, broad * vec2(.36, .57) + time * vec2(.027, -.043)).rg * 2.0 - 1.0;
	vec2 chop = texture(wave_normals, detail * vec2(.94, 1.56) + time * vec2(-.059, -.031)).rg * 2.0 - 1.0;
	return swell * .111 + vec2(-chop.y, chop.x) * .047;
}

#include "res://scripts/experiments/klyaksa_diorama/painted_lake.gdshaderinc"

void vertex() {
	basin = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	if (sky_pass) {
		// At low tilt the water plane ends below the top of the frame.
		POSITION = vec4(vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0, CLIP_SPACE_FAR + .00001, 1.);
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

vec3 miniature_surface(vec2 p, vec3 eye) {
	float current = lake_noise(p * .31 + vec2(-.91, .5));
	float sand = lake_noise(p * vec2(5.8, 6.7));
	vec2 ink_feet = ink_center.xz;
	vec2 from_ink = p - ink_feet;
	float d_ink = length(from_ink);
	float d_feet = length(p - knight_feet);
	float time = fixed_time < 0.0 ? TIME : fixed_time;
	vec2 slope = surface_slope(p, time);

	float wake = 0.0;
	for (int i = 0; i < 2; i++) {
		vec4 step_wave = foot_ripples[i];
		vec2 offset = p - step_wave.xy;
		float distance_to_step = length(offset);
		float packet = wave_packet(distance_to_step, step_wave.z, 1.42, .20) * step_wave.w;
		slope += offset / max(distance_to_step, .05) * packet * .24;
		wake += abs(packet);
	}
	float spread = fract(time * .31);
	float ink_wake = wave_packet(max(d_ink - .80, 0.0), spread, 2.6, .32);
	ink_wake *= (.62 + .38 * sin(from_ink.x * 2.9 - from_ink.y * 1.8)) * smoothstep(.16, .78, d_ink);
	slope += from_ink / max(d_ink, .05) * ink_wake * .095;

	float shore = smoothstep(2.5, 11.6, abs(p.x) + max(p.y - .7, 0.0) * .77);
	float depth_guess = mix(1.05 + current * .50, .33 + current * .30, shore);
	vec3 normal = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 through = refract(-eye, normal, .75);
	// The horizontal parallax comes from Snell's law, with limited travel
	// at grazing angles. The depth map is filtered separately from the waves.
	vec2 shift = through.xz / max(.45, -through.y) * depth_guess;
	vec2 bed_uv = (p + shift - bed_bounds.xy) / bed_bounds.zw;
	float in_bed = step(0.0, bed_uv.x) * step(0.0, bed_uv.y)
		* step(bed_uv.x, 1.0) * step(bed_uv.y, 1.0);
	vec3 stone = texture(bed_map, bed_uv).rgb * in_bed;
	float exposed = smoothstep(.025, .32, stone.r) * smoothstep(.015, .35, stone.b);
	float column = mix(depth_guess, max(1.0 - stone.r * 1.25, .085), exposed);
	float relief = 0.0;
	if (stone_microrelief && exposed > .01) {
		float adjacent = texture(bed_map, bed_uv + moon_direction.xz * .0070).r;
		relief = clamp((stone.r - adjacent) * 2.8, -.41, .43);
	}
	vec3 gravel = mix(vec3(.019, .042, .057), vec3(.071, .110, .117), sand * .63 + current * .37);
	vec3 rock = mix(vec3(.075, .096, .112), vec3(.237, .276, .256), stone.g);
	rock *= .92 + relief * 1.31 + sand * .23;
	vec3 floor_light = mix(gravel, rock, exposed);
	vec3 absorption = exp(-column * vec3(2.63, 1.28, 1.16) / max(.50, eye.y));
	vec3 ink_blue = mix(vec3(.022, .035, .066), vec3(.037, .065, .100), current);
	vec3 shallow = vec3(.047, .097, .109) * (.77 + current * .33);
	vec3 pigment = mix(ink_blue, shallow, shore * .80);
	vec3 color = floor_light * absorption + pigment * (1.0 - absorption);

	float roughness = clamp(.24 + current * .23 + sand * .10 + wake * .25
		+ abs(ink_wake) * .12 - shore * .05, .18, .77);
	float grazing = 1.0 - clamp(dot(eye, normal), 0.0, 1.0);
	float fresnel = .0204 + .9796 * pow(grazing, 5.0);
	vec3 ray = reflect(-eye, normal);
	vec3 sample_at = vec3(p.x, .006, p.y);
	vec3 sky = mix(vec3(.026, .035, .064), vec3(.102, .124, .179), smoothstep(.04, .72, ray.y));
	color = mix(color, sky, clamp(fresnel * reflection_strength, 0.0, .88));
	float cast_shadow = 0.0;
	if (knight_shadow_quality > 0 && d_feet < 19.0 && cold_light > .01) {
		cast_shadow = knight_moon_shadow(sample_at);
	}
	color *= 1.0 - cast_shadow * min(cold_light, 1.0) * .56;

	// The light path is the specular response of crossed wave normals
	// to the same directional moon used by the wet rocks.
	float facing_moon = max(dot(ray, moon_direction), 0.0);
	float sheen = pow(facing_moon, mix(46.0, 22.0, roughness));
	float pin_light = pow(facing_moon, mix(238.0, 65.0, roughness));
	vec3 moon_silver = vec3(.47, .54, .67) * (sheen * .24 + pin_light * .70);
	color += moon_silver * cold_light * reflection_strength * (.50 + fresnel * 2.0)
		* (.55 + sand * .45) * (1.0 - cast_shadow * .90);
	float lanterns = lantern_glint(p, shore_light, eye, normal, current)
		+ lantern_glint(p, far_light, eye, normal, current) * .63;
	color += vec3(.63, .30, .11) * lanterns * warm_light * reflection_strength;

	float ink_spill = 1.0 / (1.0 + d_ink * d_ink * .72);
	color += ink_spill * vec3(.114, .014, .092);
	if (jetty) {
		// Follow the moon's azimuth as the camera orbits. The broad sheen
		// follows the flat surface, while individual flecks follow the waves.
		vec2 across = vec2(-moon_direction.z, moon_direction.x);
		float offset = dot(mix(-eye.xz, ray.xz, .42), across);
		float trail = exp2(-295.0 * offset * offset) * smoothstep(.71, .97, facing_moon);
		float flicker = lake_noise(p * vec2(1.78, 11.38) + vec2(.07 * time, .42 * time));
		float drift = dot(slope, vec2(.51, .89));
		float fleck = smoothstep(.49, .85, flicker + drift * .68) * (.46 + .64 * sand);
		vec3 silver = vec3(.064, .098, .165) + vec3(.66, .72, .87) * fleck;
		color += silver * trail * reflection_strength * cold_light * (1.0 - cast_shadow);

		float gold = lantern_glint(p, vec3(6.55, 1.46, 5.97), eye, normal, current);
		float glow = exp(-dot(from_ink * vec2(.43, .34), from_ink * vec2(.43, .34)));
		glow *= .4 + 1.23 * flicker + drift;
		color += vec3(.03, .059, .095) * (.55 + current * .47) * (1.0 - cast_shadow);
		color += reflection_strength * (vec3(.84, .392, .098) * (.70 * gold + .74 * lanterns) * warm_light
			+ vec3(.231, .024, .314) * glow * (.21 + .79 * sand) + vec3(.13, .006, .136) * ink_spill);
	}
	vec2 near_boots = (p - knight_feet) * vec2(1.76, 2.62);
	vec2 ink_contact = from_ink * vec2(.41, 1.26);
	color *= 1.0 - .52 * exp(-dot(near_boots, near_boots) * 1.84)
		- .41 * exp(-dot(ink_contact, ink_contact) * 1.60);

	if (reflection_strength > .01 && (d_feet < 6.5 || d_ink < 7.0)) {
		float sheen_weight = (1.0 - roughness * .72) * (.66 + fresnel * 2.0);
		if (d_feet < 6.5) {
			vec3 ripple_normal = normalize(vec3(slope.x * .34, 1.0, slope.y * .46));
			vec3 knight_ray = reflect(-eye, ripple_normal);
			vec3 hit = actor_projection(sample_at, knight_ray, knight_center, knight_right,
				vec3(0.0, 1.0, 0.0), knight_extent);
			vec4 mirrored = reflected_actor(knight_art, knight_cell, hit, .24);
			float fade = 1.0 - smoothstep(4.5, 6.5, d_feet);
			color += mirrored.rgb * mirrored.a * reflection_strength * sheen_weight * .74 * fade
				* vec3(.73, .84, .96);
		}
		if (d_ink < 7.0) {
			vec3 hit = actor_projection(sample_at, ray, ink_center, camera_right, vec3(0.0, 1.0, 0.0), ink_extent);
			vec4 mirrored = reflected_actor(ink_art, vec4(0.0, 0.0, 1.0, 1.0), hit, .76);
			color += mirrored.rgb * mirrored.a * reflection_strength * sheen_weight * .88
				* vec3(.94, .46, .87);
		}
	}
	return color;
}

void fragment() {
	if (painted_lake) {
		vec2 uv = painting_uv(SCREEN_UV, VIEWPORT_SIZE, INV_VIEW_MATRIX[2].xyz);
		float t = fixed_time < 0.0 ? TIME : fixed_time;
		if (sky_pass) {
			ALBEDO = painted_background(uv, t);
		} else {
			vec3 eye = normalize(CAMERA_POSITION_WORLD - vec3(basin.x, 0.0, basin.y));
			ALBEDO = painted_surface(uv, basin, eye, t);
		}
	} else if (miniature) {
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
