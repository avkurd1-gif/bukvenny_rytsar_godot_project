#include "res://scripts/experiments/brod_exit/street_light.gdshaderinc"

uniform vec3 moon_direction = vec3(.51, .53, -.68);
uniform vec4 moon_color : source_color = vec4(.65, .76, .94, 1.0);
uniform vec3 sky_moon_direction = vec3(.464, .13, -.884);
uniform vec4 fog_color : source_color = vec4(.26, .36, .47, 1.0);
uniform vec4 lamp_color : source_color = vec4(1.0, .66, .32, 1.0);
uniform vec3 monster_position;
uniform float monster_light;
uniform bool ground_fog = true;
uniform float fog_height = 1.2;
uniform float fog_speed = .72;
uniform float fog_reach = 19.0;
uniform bool rays = true;
uniform int ray_count = 3;
uniform float ray_intensity = 1.0;
uniform float ray_width = 1.0;
uniform float ray_density = 1.0;
uniform float ray_scatter = .55;
uniform float corruption_range = 1.25;
uniform float corruption_strength = .65;
uniform int corruption_count = 5;

float local_scatter(vec3 at, vec3 origin, vec3 ray, float reach, float radius) {
	vec3 offset = at - origin;
	vec3 error = ray * clamp(dot(offset, ray), 0.0, reach) - offset;
	return exp(-dot(error, error) * radius);
}

float shaft(vec3 foot, float width, vec3 origin, vec3 ray, float limit, float time) {
	vec3 offset = origin - foot;
	float slope = dot(ray, moon_direction);
	float det = max(1.0 - slope * slope, .005);
	float image_dist = (slope * dot(offset, moon_direction) - dot(offset, ray)) / det;
	if (image_dist < 0.0 || image_dist > limit + width * 2.0) { return 0.0; }
	vec3 closest = origin + ray * min(image_dist, limit - .08);
	float axial = dot(closest - foot, moon_direction);
	vec3 span = closest - foot - moon_direction * axial;
	float r = width * ray_width * (1.0 + axial * .04);
	float shape = 1.0 - smoothstep(.04, r, length(span));
	shape *= smoothstep(-1.3, 1.8, axial) * (1.0 - smoothstep(7.5, 14.0, axial));
	shape *= smoothstep(.10, 1.8, limit - image_dist);
	if (shape <= .002) { return 0.0; }
	float grain = street_noise(closest.xz * vec2(.63, .28) + closest.y * .37 - time * .027);
	float occlusion = street_moon_visibility(closest, moon_direction);
	return shape * occlusion * mix(.53, 1.08, grain) * mix(.58, 1.0, ray_scatter);
}

// Integrate only the low bank behind the duelling ground. The opaque depth
// clips the interval before the bank can wash out a knight, a wall, or the HUD.
float forest_mist(vec3 origin, vec3 ray, float reach, float time) {
	if (ray.z >= -.01) { return 0.0; }
	float begin = max(0.0, (-32.4 - origin.z) / ray.z);
	float end = min(reach, begin + 31.0);
	float ceiling = max(fog_height * 2.65, .42);
	if (abs(ray.y) > .0001) {
		vec2 layer = (vec2(.02, ceiling) - origin.y) / ray.y;
		begin = max(begin, min(layer.x, layer.y));
		end = min(end, max(layer.x, layer.y));
	} else if (origin.y > ceiling || origin.y < .02) {
		return 0.0;
	}
	if (end <= begin) { return 0.0; }
	float density = 0.0;
	float interval = (end - begin) * .20;
	for (int i = 0; i < 5; i++) {
		vec3 p = origin + ray * (begin + (float(i) + .5) * interval);
		float billow = street_noise(p.xz * vec2(.26, .24) + vec2(.028, -.034) * time);
		float wisps = street_noise(p.xz * vec2(.51, .52) + vec2(-.021, .034) * time + billow + p.y * .23);
		float roll_in = smoothstep(32.4, 41.0 - fog_reach * .11, -p.z);
		float along_banks = mix(.72, 1.0, smoothstep(2.2, 6.0, abs(p.x)));
		float bank_top = ceiling * mix(.36, 1.0, billow) * mix(.64, 1.0, roll_in);
		float height_mask = (1.0 - smoothstep(.16, bank_top, p.y)) * smoothstep(.02, .34, p.y);
		density += height_mask * roll_in * along_banks * smoothstep(.24, .74, billow * .66 + wisps * .34);
	}
	return 1.0 - exp(-density * interval * .29);
}

float cloud_hash(vec2 cell) {
	vec3 key = fract(vec3(cell.xyx) * vec3(.1031, .11369, .13787));
	key += dot(key, key.yzx + 19.19);
	return fract((key.x + key.y) * key.z);
}

float cloud_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	float left = mix(cloud_hash(cell), cloud_hash(cell + vec2(0.0, 1.0)), blend.y);
	float right = mix(cloud_hash(cell + vec2(1.0, 0.0)), cloud_hash(cell + vec2(1.0, 1.0)), blend.y);
	return mix(left, right, blend.x);
}

vec3 settlement_sky(vec3 ray, float time) {
	vec2 angles = vec2(atan(ray.x, -ray.z), asin(clamp(ray.y, -1.0, 1.0)));
	vec2 drift = vec2(time * .005, time * .002);
	vec2 wind = angles * vec2(5.1, 15.0) + drift;
	float cover = cloud_noise(wind) * .68 + cloud_noise(wind * 2.45 + vec2(9.3, 5.7)) * .32;
	float clouds = smoothstep(.54, .79, cover);
	float horizon = 1.0 - smoothstep(-.075, .38, ray.y);
	vec3 sky = mix(vec3(.026, .035, .064), vec3(.063, .093, .150), horizon);
	sky = mix(sky, vec3(.100, .133, .188), clouds * .45);

	vec3 disk_direction = normalize(sky_moon_direction);
	float separation = length(ray - disk_direction);
	float rim = 1.0 - smoothstep(.0165, .020, separation);
	float halo = exp(-separation * 21.0);
	float passing_cloud = cloud_noise(wind * vec2(3.2, 4.4) + vec2(13.6, 8.3));
	float moon_cloud = exp(-separation * 9.0) * smoothstep(.44, .75, passing_cloud);
	float veil = clamp(clouds * .5 + moon_cloud * .68, 0.0, .79);
	float mottling = .78 + cloud_noise(angles * 156.0) * .22;
	sky += vec3(.48, .57, .81) * (halo * (.28 + clouds * .20) + moon_cloud * .10);
	sky += vec3(.78, .87, .98) * rim * mottling * (1.0 - veil);
	return sky;
}

vec3 street_air(vec3 shaded, vec3 world, vec3 origin, float distant, float raw, float time) {
	vec3 delta = world - origin;
	vec3 ray = normalize(delta);
	float reach = length(delta);
	float haze = smoothstep(34.0, 36.0 + fog_reach * .76, -world.z) * step(.00001, raw);
	float time_drift = time * fog_speed;
	float fog = 0.0;
	float banks = 0.0;
	if (ground_fog && fog_density > .01) {
		banks = forest_mist(origin, ray, reach, time_drift);
		fog = (haze * .19 + banks * .43) * fog_density;
	}
	if (raw < .00001) {
		shaded = settlement_sky(ray, time);
	} else {
		// Blend the distant, level terrain into the horizon before the ground mesh ends.
		float horizon_ground = smoothstep(13.0, 29.0, abs(world.x))
			* smoothstep(24.0, 50.0, reach) * (1.0 - smoothstep(.05, .26, world.y));
		shaded = mix(shaded, vec3(.061, .087, .13), horizon_ground * .88);
	}
	float lamp = local_scatter(lantern_position, origin, ray, reach, 1.64);
	float ink = local_scatter(monster_position, origin, ray, reach, 2.1);
	vec3 mist = fog_color.rgb * mix(.68, .90, banks) + lamp_color.rgb * lamp * lantern_strength * .095;
	shaded = mix(shaded, mist, clamp(fog, 0.0, .44));
	shaded += (lamp_color.rgb * lamp * lantern_strength * .135
		+ vec3(.36, .029, .31) * ink * monster_light * .033) * float(ground_fog) * min(fog_density, 1.4);
	if (ground_fog && corruption_strength > .0 && fog > .015 && banks > .10) {
		shaded += vec3(.15, .019, .19) * fog * corruption_strength
			* corruption_spill(world, corruption_range, corruption_count) * .28;
	}
	if (rays && ray_intensity > .01 && ray_density > .01 && reach > 8.0) {
		float beam = shaft(vec3(2.4, .37, -34.3), 1.32, origin, ray, reach, time_drift);
		beam += shaft(vec3(6.5, .61, -33.2), 1.03, origin, ray, reach, time_drift) * .75;
		if (ray_count > 2) {
			beam += shaft(vec3(-.2, .5, -39.5), 1.34, origin, ray, reach, time_drift) * .66;
		}
		shaded += moon_color.rgb * clamp(beam * .30 * ray_intensity * ray_density, 0.0, .38);
	}
	return shaded;
}
