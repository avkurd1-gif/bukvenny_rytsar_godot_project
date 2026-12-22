uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 focus_center;
uniform vec2 field_planes = vec2(-5.0, 5.0);
uniform bool dof = true;
uniform bool auto_focus = true;
uniform float strength = 1.0;
uniform float focus_width = 2.5;
uniform float near_blur = 1.1;
uniform float far_blur = 1.0;
uniform float falloff = 3.5;
uniform float focus_tilt = .17453;
uniform float fog_density = .8;
uniform float ao = .85;
uniform int taps = 6;
uniform vec3 lantern_position;
uniform float lantern_strength = 1.0;
uniform float lateral_blur = 0.0;
uniform vec2 field_sides = vec2(-12.0, 12.0);
uniform bool lake_air = false;
uniform bool painted_background = false;
uniform float fixed_time = -1.0;

#ifdef STREET_ATMOSPHERE
#include "res://scripts/experiments/brod_exit/street_atmosphere.gdshaderinc"
#endif

uniform bool alchemy = false;
vec3 view_at(vec2 uv, float depth, mat4 inverse_projection) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
#endif
	vec4 result = inverse_projection * vec4(ndc, 1.0);
	return result.xyz / result.w;
}

float battle_blur_radius(vec3 world, float focus_depth, float plane) {
	float tilt = tan(focus_tilt);
	float tilted_plane = plane + (world.y - focus_center.y) * tilt;
	if (!auto_focus) {
		float blur = tilted_plane > 0.0 ? near_blur : far_blur;
		float defocus = smoothstep(focus_width, focus_width + falloff * 1.65, abs(tilted_plane));
		return min(15.0, defocus * blur * 8.0 * strength * focus_depth);
	}

	// Protect the entire dodge area, including its outer corners, at both camera pitches.
	vec3 local = world;
	float far_limit = 6.35;
	float near_limit = 3.93;
	float side_limit = 9.80;
#ifdef STREET_ATMOSPHERE
	local.xz -= focus_center.xz;
	near_limit = 4.45;
	side_limit = 6.11;
	far_limit = 6.55;
#elif defined(LIBRARY_OPTICS)
	near_limit = alchemy ? 4.92 : 5.94;
	side_limit = alchemy ? 7.61 : 7.04;
	far_limit = 6.52;

#endif
	float guard = max(0.,focus_width-.68);
	float softness = max(.5,falloff/3.2);
	float forward = local.z + local.y * (tilt - .14054);
	float front = smoothstep(near_limit+guard,near_limit+guard+2.56*softness,forward);
	float sides = smoothstep(side_limit+guard,side_limit+guard+2.94*softness,abs(local.x));
	float beyond = smoothstep(far_limit+guard,far_limit+guard+8.8*softness,-forward);
#ifdef LIBRARY_OPTICS
	beyond = smoothstep(far_limit+guard,far_limit+guard+(alchemy ? 5.85 : 6.45)*softness,-forward);
	beyond *= alchemy ? 1.16 : .88;
#endif
	float relief = smoothstep(.08,.98,world.y);
	float nearest_part = front * (.62+.38*relief);
	float lateral = sides * (.20+.41*relief)*smoothstep(-7.2,5.6,forward);
#ifdef STREET_ATMOSPHERE
	// Hold individual branches at the mouth of the path in focus.
	beyond = .75*smoothstep(8.15+guard,19.7+guard,-forward);
#endif
	float blur = max(nearest_part,lateral) * near_blur * 8.6;
#ifdef LIBRARY_OPTICS
	blur *= mix(1.,1.32,relief);
#endif
	return min(18., max(blur,beyond*far_blur*6.05)*strength*focus_depth);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 sample_cell = vec4(dot(cell, vec2(127.1, 311.7)));
	vec4 corners = fract(sin(sample_cell + vec4(0.0, 127.1, 311.7, 438.8)) * 43758.54);
	return mix(mix(corners.x, corners.y, part.x), mix(corners.z, corners.w, part.x), part.y);
}

vec3 battle_aperture_sample(vec2 uv, float radius, float depth, mat4 inverse_projection, vec2 viewport_size) {
	float lod = clamp(log2(max(.01, radius * viewport_size.y / 576.0)) - 1.34, 0.0, 3.52);
	vec3 weighted = textureLod(scene_color, uv, lod).rgb;
	float mass = 1.0;
	vec2 aperture = vec2(1.0, .86) * radius * (viewport_size.y / 576.0) / viewport_size;
	for (int i = 0; i < 12; i++) {
		if (i >= taps) { break; }
		float turn = float(i) * 2.399963;
		float ring = sqrt((float(i) + .45) / float(taps)) * .69;
		vec2 at = uv + vec2(cos(turn), sin(turn)) * aperture * ring;
		float sample_depth = -view_at(at, texture(scene_depth, at).r, inverse_projection).z;
		float separation = (sample_depth - depth) / max(depth, 1.0);
		float weight = 1.0 - smoothstep(.048, .142, abs(separation));
		weighted += textureLod(scene_color, at, lod).rgb * weight;
		mass += weight;
	}
	return weighted / mass;
}

float soft_light(vec3 source,vec3 origin,vec3 ray,vec3 direction,float spread) {
	vec3 to_lamp = source - origin;
	vec3 offset = direction*clamp(dot(to_lamp,direction),0.,length(ray))-to_lamp;
	return exp(-length(offset)*spread);
}

float contact_at(vec2 uv, float center_z, mat4 inverse_projection) {
	float z = view_at(uv, texture(scene_depth, uv).r, inverse_projection).z - center_z;
	return smoothstep(.028, .15, z) * (1.0 - smoothstep(.34, .92, z));
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float raw = texture(scene_depth, uv).r;
	vec3 view = view_at(uv, raw, INV_PROJECTION_MATRIX);
	vec3 world = (INV_VIEW_MATRIX * vec4(view, 1.0)).xyz;
	vec2 toward_eye = normalize((CAMERA_POSITION_WORLD - focus_center).xz);
	float plane = dot((world - focus_center).xz, toward_eye);
	float focal_depth = -(VIEW_MATRIX * vec4(focus_center, 1.0)).z;
	float perspective = clamp(focal_depth / max(-view.z, 1.0), .66, 1.55);
	float radius = battle_blur_radius(world, perspective, plane);
	// The paint already contains a soft forest and foreground.
	if (painted_background) {
		radius *= .23;
	}
	vec3 shaded = textureLod(scene_color, uv, 0.0).rgb;
	if (dof && radius > .7 && raw > .00001) {
		vec3 softened = battle_aperture_sample(uv, radius, -view.z, INV_PROJECTION_MATRIX, VIEWPORT_SIZE);
		shaded = mix(shaded, softened, smoothstep(.9, 3.9, radius));
	}
	if (ao > .01 && raw > .00001) {
		vec2 px = vec2(3.55 * VIEWPORT_SIZE.y / 720.) / VIEWPORT_SIZE;
		float contact = contact_at(uv + px, view.z, INV_PROJECTION_MATRIX)
			+ contact_at(uv - px, view.z, INV_PROJECTION_MATRIX);
		if (taps > 4) {
			contact += contact_at(uv + vec2(-px.x, px.y) * 1.5, view.z, INV_PROJECTION_MATRIX)
				+ contact_at(uv + vec2(px.x, -px.y) * 1.5, view.z, INV_PROJECTION_MATRIX);
		}
		float in_focus = dof ? 1.-smoothstep(.72,4.,radius) : 1.;
		shaded *= 1.-clamp(contact * ao * .215,0.,.48)*in_focus;
	}

	float time = fixed_time < 0.0 ? TIME : fixed_time;
	vec3 ray = world-CAMERA_POSITION_WORLD;
	vec3 direction = normalize(ray);
	float geometry = step(.00001,raw);
#ifdef STREET_ATMOSPHERE
	shaded = street_air(shaded,world,CAMERA_POSITION_WORLD,field_planes.x-plane,raw,time);
	// Preserve the near tree line. Suppress only the flat horizon over the backwater.
	float edge_sky = smoothstep(40.,52.,-world.z)*geometry;
	float mist = noise_at(world.xz*.19 + vec2(time*.013,0.));
	float band = (1.-smoothstep(.05,.46,world.y))*smoothstep(37.,46.,-world.z);
	float fade = max(edge_sky*(.17+.28*mist),band*.95*geometry);
	shaded = mix(shaded,vec3(.065,.094,.133)+mist*vec3(.063,.10,.138),fade);
	shaded *= 1.-.19*smoothstep(6.3,11.8,world.z-focus_center.z)*geometry;
	shaded += vec3(.31,.13,.028)*soft_light(lantern_position,CAMERA_POSITION_WORLD,ray,direction,1.66)*lantern_strength;
#elif defined(LIBRARY_OPTICS)
	float far_air = smoothstep(5.35,12.5,-world.z)*geometry;
	float floor_air = 1.-smoothstep(.0,3.8,world.y);
	float mist = noise_at(world.xz*.52 + vec2(time*.027,0.));
	vec3 hue = alchemy ? vec3(.41,.103,.58) : vec3(.126,.185,.365);
	float passage = smoothstep(9.8,16.,-world.z)*geometry;
	float loft = smoothstep(2.4,6.6,world.y);
	float surround = smoothstep(6.6,11.1,abs(world.x));
	float corners = smoothstep(5.45,8.35,world.z)*smoothstep(3.05,7.8,abs(world.x));
	shaded *= 1. - .32*corners - .19*surround - .16*loft;
	if (alchemy) {
		shaded *= 1.-.18*passage;
		shaded += vec3(.115,.073,.194)*passage*(.5+mist*.6);
		shaded += vec3(.12,.032,.17) * exp(-.095*world.x*world.x-.3*pow(abs(world.y-2.7),2.))*passage;
		shaded += hue * far_air * fog_density * (.018 + (.22+.78*mist)*floor_air*.23);
	} else {
		shaded += hue * far_air * fog_density * (.055 + (.34+.66*mist)*floor_air*.24);
	}
	// Scattered light from emissive glass or flames, before depth-aware grading.
	vec3 spread = textureLod(scene_color,uv,3.6).rgb;
	vec3 halo = max(spread-vec3(.14),vec3(.0));
	shaded += halo * (.19+.19*far_air)*fog_density;
	float hand = sign(direction.x);
	vec3 origin = CAMERA_POSITION_WORLD;
	if (alchemy) {
		float wick = soft_light(vec3(hand*8.06,2.52,1.22),origin,ray,direction,1.76);
		wick += soft_light(vec3(hand*4.45,2.70,-8.67),origin,ray,direction,1.6);
		float glass = soft_light(vec3(hand*5.49,1.65,6.89),origin,ray,direction,1.87);
		float book = soft_light(vec3(.0,3.54,-7.76),origin,ray,direction,1.41);
		shaded += vec3(.81,.133,.97)*(.94*wick+.29*glass+.50*book)*fog_density;
	} else {
		float wick = 0.;
		wick += soft_light(vec3(hand*5.33,1.99,8.17),origin,ray,direction,2.42);
		wick += soft_light(vec3(hand*6.33,2.78,7.70),origin,ray,direction,2.85);
		shaded += vec3(.65,.268,.044)*wick*fog_density*.78;
	}
#else
	if (!painted_background) {
		float bank = noise_at(world.xz * vec2(.27,.44)+time*vec2(.02,-.054));
		float low_fog = 1.-smoothstep(.12,1.30 + bank*.83,world.y);
		float fog = smoothstep(7.7,19.,-world.z)*(.12 + low_fog*(.115+bank*.31))*fog_density*geometry;
		shaded *= 1. - .21*smoothstep(7.8,13.4,abs(world.x))*geometry;
		shaded = mix(shaded, vec3(.145,.245,.391),clamp(fog,0.,.61));
		vec3 warm = vec3(.0);
		for (int i=0;i<3;i++) {
			vec3 light = i==0 ? lantern_position : (i==1 ? vec3(6.35,.78,-17.3) : vec3(6.55,1.46,5.97));
			vec3 toward = light - CAMERA_POSITION_WORLD;
			vec3 offset = direction*clamp(dot(toward,direction),0.,length(ray))-toward;
			warm += vec3(.32,.147,.038)*exp(-length(offset)*2.02)*lantern_strength;
		}
		shaded += warm;
	}
#endif
	ALBEDO = shaded;
	ALPHA = 1.;
}
