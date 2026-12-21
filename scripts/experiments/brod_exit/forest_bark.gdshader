shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float infection_amount = 1.0;
uniform float infection_light = .65;
uniform float infection_pulse = .75;
varying vec3 bark_color;
varying vec3 position_world;
varying vec2 infection;

#include "res://scripts/experiments/brod_exit/street_light.gdshaderinc"

void vertex() {
	bark_color = COLOR.rgb;
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	infection = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 bark = vec2(UV.x * 31.0, UV.y * 3.5);
	float ridge = street_noise(bark + infection.y * 4.3);
	float grain = street_noise(bark * vec2(3.2, 3.9));
	float age = street_noise(position_world.xz * 1.4 + position_world.y * .6);
	ALBEDO = bark_color * (.47 + ridge * .44 + grain * .22);
	ROUGHNESS = mix(.94, .61, ridge * age);
	SPECULAR = .29;

	if (infection.x > .02 && infection_amount > .01 && infection_light > .01) {
		float coverage = smoothstep(.5, .76, infection.x + (infection_amount - 1.0) * .95);
		float y = UV.y;
		float wander = street_noise(vec2(y * 6.6, infection.y * 17.0)) - .5;
		float detail = street_noise(vec2(y * 18.0, infection.y * 5.3)) - .5;
		float groove = UV.x * 2.0 + wander * .47 + detail * .13 + infection.y;
		float delta = abs(fract(groove) - .5);
		float forks = abs(fract(groove + .14 * sin(y * 9.4 + infection.y * 9.0)) - .5);
		float join = smoothstep(.39, .73, street_noise(vec2(y * 7.1, infection.y * 11.0)));
		float vein = max(1.0 - smoothstep(.008, .053, delta),
			(1.0 - smoothstep(.005, .029, forks)) * join * .73);
		float stain = 1.0 - smoothstep(.02, .24, min(delta, forks));
		float continuity = smoothstep(.27, .63, street_noise(vec2(y * 13.0, infection.y * 3.0)));
		float pulse = .9 + .10 * sin(TIME * infection_pulse + y * 4.0 + infection.y * 6.28);
		ALBEDO = mix(ALBEDO, vec3(.085, .021, .106), stain * coverage * .58);
		EMISSION = vec3(.48, .016, .72) * vein * continuity * coverage * infection_light * pulse * 1.25;
	}
	float silver = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),1.8);
	EMISSION += vec3(.12,.17,.245)*(.091+silver*.91)*(.28+.72*ridge);
}
