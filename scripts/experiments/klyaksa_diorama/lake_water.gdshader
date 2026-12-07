shader_type spatial;
render_mode unshaded, cull_disabled;

varying vec2 basin;
uniform float ink_presence = 1.0;

#include "res://scripts/exploration_walk/lake_water_surface.gdshaderinc"

void vertex() {
	basin = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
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
	ALBEDO = color;
}
