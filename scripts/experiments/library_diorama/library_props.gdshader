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
	ROUGHNESS = mix(.47,.86,mottling);
	SPECULAR = .23;
	vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float incidence = max(dot(normal_world, -normalize(moon_ray)), 0.0);
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	EMISSION = ALBEDO * (vec3(.39,.55,1.) * window_moonlight(world) * incidence +
		vec3(.21,.15,.26)*(.63+.37*hairline)+vec3(.29,.26,.44)*rim);
	float ledge = exp(-abs(world.z+2.10)*.75 - abs(abs(world.x)-7.52)*.67 - abs(world.y-1.6)*.52);
	if (!laboratory) {
		EMISSION += ALBEDO * vec3(1.25,.62,.22)*ledge;
	}
	if (!laboratory) {
		float shelf = smoothstep(7.55,9.68,abs(world.x));
		float into_shadow = 1.-shelf*(.16+.5*smoothstep(1.7,5.8,world.y));
		ALBEDO *= into_shadow;
		EMISSION *= into_shadow;
		float silver = max(dot(normal_world,normalize(vec3(-sign(world.x)*.66,.84,-.35))),0.);
		EMISSION += ALBEDO*vec3(.24,.32,.49)*silver*smoothstep(6.7,8.,abs(world.x))*into_shadow;
	}
	if (laboratory) {
		EMISSION += lab_light(world, normal_world) * ritual_light * (.21 + mottling * .38);
	}
}
