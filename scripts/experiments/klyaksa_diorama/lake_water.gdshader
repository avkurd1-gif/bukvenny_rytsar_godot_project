shader_type spatial;
render_mode unshaded, cull_disabled;

varying vec2 basin;
uniform float ink_presence = 1.0;
uniform bool miniature = false;
uniform vec3 shore_light;
uniform vec3 far_light;
uniform float cold_light = 1.0;
uniform float warm_light = 1.0;
uniform float reflection_strength = 1.0;

#include "res://scripts/exploration_walk/lake_water_surface.gdshaderinc"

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

void fragment() {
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
	if (miniature) {
		vec3 eye = normalize(CAMERA_POSITION_WORLD - vec3(p.x, 0, p.y));
		vec3 normal = normalize(vec3((chop - .5) * .18, 1.0, (fine - .5) * .12));
		float silver = reflected * (.12 + fine * .21) * cold_light;
		float lanterns = lantern_glint(p, shore_light, eye, normal, chop)
			+ lantern_glint(p, far_light, eye, normal, chop) * .63;
		float ink_glint = exp(-length((p - vec2(.0, -2.54)) * vec2(.96, .65)))
			* smoothstep(.43, .81, ripple + chop * .28) * ink_presence;
		color = color * vec3(.90, .89, .78) + vec3(.01, .008, .016);
		color += reflection_strength * (vec3(.69, .76, .89) * silver
			+ vec3(1., .48, .13) * lanterns * warm_light
			+ vec3(.63, .057, .32) * ink_glint * .54);
	}
	ALBEDO = color;
}
