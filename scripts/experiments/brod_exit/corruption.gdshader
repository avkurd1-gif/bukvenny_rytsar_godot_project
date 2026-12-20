shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 center;
uniform vec3 extent;
uniform float seed;
uniform float emissive = .65;
uniform float pulse = .75;
uniform float specks = .55;
varying vec3 location;

#include "res://scripts/experiments/brod_exit/street_light.gdshaderinc"

void vertex() {
	location = VERTEX;
}

void fragment() {
	vec3 local = (location - center) / extent;
	vec2 p = vec2(local.x + local.z * .83, local.y);
	float edge = length(local);
	float mottling = street_noise(p * 4.3 + seed);
	float patch = 1.0 - smoothstep(.47, 1.0, edge + (mottling - .40) * .46);
	if (patch < .29) { discard; }
	vec2 vein = p + vec2(street_noise(p * 3.2 + seed) - .5, 0.0) * .51;
	float branch = min(abs(vein.x - vein.y * .38),
		min(abs(vein.x + vein.y * .63 + .08), abs(vein.x - .36 + abs(vein.y - .1) * .71)));
	float width = mix(.021, .051, street_noise(p * 8.0 + seed));
	float line = 1.0 - smoothstep(width * .32, width, branch);
	float thread = line * mix(.26, 1.0, smoothstep(.29, .73, street_noise(p * 6.7 + seed))) * patch;
	float edge_glow = (1.0 - smoothstep(.0, width * 2.25, branch)) * patch;
	float slow = (.83 + .17 * sin(p.y * 3.2 + TIME * pulse * .85 + seed))
		* (.93 + .07 * sin(TIME * pulse * 1.43 + seed));
	float pinprick = smoothstep(.96, .994, street_noise(floor(p * 31.0) + seed)) * patch * specks;
	if (max(edge_glow, pinprick) < .14) { discard; }
	ALBEDO = mix(vec3(.051, .022, .064), vec3(.106, .043, .127), mottling);
	SPECULAR = .44;
	ROUGHNESS = .69;
	EMISSION = vec3(.58, .048, .91) * ((thread * slow * 1.64 + edge_glow * .18 + pinprick * .22) * emissive);
}
