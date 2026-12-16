shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/experiments/library_diorama/library_window_light.gdshaderinc"
#include "res://scripts/experiments/library_diorama/alchemy_light.gdshaderinc"

uniform bool laboratory = false;
uniform float ritual_light = 1.0;
varying vec3 world;

float grain_at(vec2 p) {
	vec3 key = fract(vec3(p.xyx) * vec3(.1031, .11369, .13787));
	key += dot(key, key.yzx + 19.19);
	return fract((key.x + key.y) * key.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 pixel = floor(world * 44.0) / 44.0;
	vec2 surface = vec2(pixel.x + .64 * pixel.z, pixel.y + .17 * pixel.z);
	float mottling = grain_at(floor(surface * vec2(12., 17.))) * .66 + grain_at(floor(surface * 63.)) * .34;
	float hairline = sin(surface.x * 126. + sin(surface.y*12.)*.48 + mottling * 1.4) * .5 + .5;
	ALBEDO = COLOR.rgb * (.62 + mottling * .35 + hairline * .12);
	ROUGHNESS = mix(.72,.93,mottling);
	SPECULAR = .23;
	vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float incidence = max(dot(normal_world, -normalize(moon_ray)), 0.0);
	EMISSION = ALBEDO * vec3(.28, .46, .92) * window_moonlight(world) * incidence;
	if (laboratory) {
		EMISSION += lab_light(world, normal_world) * ritual_light * (.12 + mottling * .22);
	}
}
