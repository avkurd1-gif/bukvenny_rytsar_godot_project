// The illustration supplies the lake bed, trees, bank silhouettes and the
// broken silver path. No light, geometry or second moon is layered over them.
uniform sampler2D lake_paint : source_color, filter_linear_mipmap, repeat_disable;
uniform bool painted_lake = false;
uniform bool sky_pass = false;
uniform float mist_amount = .81;

// The horizon follows the viewing direction farther than the near bank.
// Preserve the proportions of the 2:1 original on the 16:9 playfield.
vec2 painting_uv(vec2 screen, vec2 viewport, vec3 back) {
	float aspect = viewport.x / viewport.y;
	float fit = min(1.10, 2.0 / aspect);
	vec2 uv = (screen - .5) * vec2(.5 * aspect, 1.0) * fit + .5;
	// Take up the 16:9 margin in the soft sky and nearest stones only.
	float border = max(0.0, (fit - 1.0) * .5);
	float top = 1.0 - smoothstep(.0, .17, screen.y);
	uv.y += border * (top - smoothstep(.83, 1., screen.y));
	float far_band = 1.0 - smoothstep(.20, .92, uv.y);
	float lift = (back.y - .374607) * .20;
	uv.y += lift * far_band - min(lift, 0.) * top;
	// Pan within the painting. A uniform crop keeps the moon round and
	// takes the silver path with it, without stretching either shore.
	float pan = back.x * .23;
	float crop = 1.0 - 2.0 * abs(pan);
	float near_bank = smoothstep(.57, 1., uv.y);
	uv = vec2(.5, .15) + (uv - vec2(.5, .15)) * crop - vec2(pan, .0);
	uv.y += .85 * (1.0 - crop) * near_bank;
	return uv;
}

float open_water(vec2 uv) {
	float side = abs(uv.x - .5);
	float land = smoothstep(.275, .395, side);
	return (1.0 - land) * smoothstep(.29, .38, uv.y) * (1.0 - smoothstep(.79, .90, uv.y));
}

vec3 painted_background(vec2 uv, float t) {
	vec3 art = texture(lake_paint, uv).rgb;
	float surface = open_water(uv);
	float amber = 1.0 - smoothstep(.006, .033, length((uv - vec2(.345, .271)) * vec2(1.6, .48)));
	float luminous = smoothstep(.18, .67, max(art.r, art.b));
	art *= mix(.48 + cold_light * .52, .12 + warm_light * .88, amber);
	// Modulate the actual painted highlights; the rocks stay still.
	float glint = lake_noise(uv * vec2(61., 245.) + t * vec2(-.47, 1.05));
	art *= 1.0 + surface * (.07 + .43 * luminous) * (glint - .5);
	art *= 1.0 + surface * luminous * (reflection_strength / 1.08 - 1.0) * .90;
	// Two slow, independently drifting veils stay over the far shore.
	float band = (uv.y - .298) * 17.0;
	float fog = exp2(-band * band) * mist_amount * (1.0 - luminous);
	float veil = lake_noise(uv * vec2(11., 43.) + vec2(t * .096, .9));
	float wisp = lake_noise(uv * vec2(24., 68.) - vec2(t * .17, t * .025));
	return art + vec3(.024, .044, .079) * fog * smoothstep(.27, .88, .68 * veil + .32 * wisp);
}

// All interaction is on the world-space water plane. Contact, shadows and
// reflections use live actor cells and disappear with the respective actors.
vec3 painted_surface(vec2 uv, vec2 p, vec3 eye, float t) {
	vec3 art = painted_background(uv, t);
	vec2 from_boots = p - knight_feet;
	vec2 from_ink = p - ink_center.xz;
	float boots = length(from_boots);
	float ink = length(from_ink);
	if (boots > 6.5 && ink > 7.0) {
		return art;
	}
	vec2 slope = surface_slope(p, t) * vec2(.29, .25);
	float step_crest = 0.0;
	for (int i = 0; i < 2; i++) {
		vec4 step_wave = foot_ripples[i];
		vec2 delta = p - step_wave.xy;
		float dist = length(delta);
		float pulse = wave_packet(dist, step_wave.z, 1.42, .20) * step_wave.w;
		slope += delta / max(dist, .05) * pulse * .16;
		step_crest += abs(pulse);
	}
	float stroke = lake_noise(p * vec2(2.4, 13.8) + vec2(-.11, .38) * t);
	float water = open_water(uv);
	vec3 origin = vec3(p.x, .006, p.y);
	vec3 ray = reflect(-eye, normalize(vec3(slope.x, 1., slope.y)));
	vec3 light = vec3(0.);
	float shine = (.25 + .75 * stroke) * reflection_strength;
	if (boots < 6.5) {
		float falloff = 1.0 - smoothstep(4.5, 6.5, boots);
		float shadow = 0.0;
		if (knight_shadow_quality > 0 && cold_light > .01) {
			shadow = knight_moon_shadow(origin) * min(cold_light, 1.0);
		}
		float contact = dot(from_boots * vec2(1.7, 2.65), from_boots * vec2(1.7, 2.65));
		art *= 1.0 - falloff * (.34 * shadow + .49 * exp(-contact));
		vec3 hit = actor_projection(origin, ray, knight_center, knight_right, vec3(0., 1., 0.), knight_extent);
		vec4 knight = reflected_actor(knight_art, knight_cell, hit, .30);
		light += knight.rgb * knight.a * falloff * shine * vec3(.55, .65, .79);
		float ring = .5 + .5 * cos(boots * 26. - t * 1.65 + slope.y);
		ring = pow(ring, 10.0) * smoothstep(.30, .65, boots) * (1.0 - smoothstep(.70, 1.54, boots));
		light += vec3(.46, .55, .81) * (ring * .65 + step_crest) * stroke * cold_light;
	}
	if (ink < 7.0 && ink_presence > .001) {
		vec3 hit = actor_projection(origin, ray, ink_center, camera_right, vec3(0., 1., 0.), ink_extent);
		vec4 blob = reflected_actor(ink_art, vec4(0., 0., 1., 1.), hit, .78);
		float ring = .5 + .5 * cos(ink * 15.0 - t * 2.1 + slope.x * 2.4);
		ring = pow(ring, 8.0) * smoothstep(1.3, 2.4, ink) * (1.0 - smoothstep(2.5, 4.6, ink));
		vec3 spill = vec3(.55, .015, .57) * (.80 * ring + .33 * exp(-.23 * ink * ink));
		light += (blob.rgb * blob.a * vec3(.94, .46, .87) + spill)
			* shine * ink_presence * (1.0 - smoothstep(4.6, 7.0, ink));
	}
	return art + light * water;
}
