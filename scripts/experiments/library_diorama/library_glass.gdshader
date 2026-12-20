shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float brightness = 1.0;
uniform float moon_side = 1.0;

float hash(vec2 p) {
	vec3 key = fract(vec3(p.xyx) * .1031);
	key += dot(key, key.yzx + 19.19);
	return fract((key.x + key.y) * key.z);
}

void fragment() {
	vec2 at = floor(UV * vec2(190.0, 230.0)) / vec2(190.0, 230.0);
	vec3 sky = mix(vec3(.073,.131,.34), vec3(.28,.50,.87), 1.0-at.y);
	float cloud = smoothstep(.38,.74,sin(at.y * 34.0 + sin(at.x*10.0) * 2.0) * .35 + .5);
	sky *= 1.0 - cloud * .29;
	float moon = length((at - vec2(.35,.38)) * vec2(1.0,1.5));
	sky += vec3(.73,.82,1.0) * (1.0-smoothstep(.058,.073,moon)) * moon_side;
	float skyline = .78 - hash(vec2(floor(at.x * 23.0),2.0)) * .14;
	float pines = step(skyline + abs(fract(at.x * 23.0)-.5) * .23, at.y);
	sky = mix(sky, vec3(.031,.050,.13), pines * .81);
	float branches = abs(fract(at.x * 4.0 + at.y * .12) - .5);
	float horizontal = abs(fract(at.y * 5.0 + at.x * .10) - .5);
	float cracks = abs(at.y - .36 - (at.x-.5) * .53 - sin(at.x*36.0)*.023);
	float lead = min(smoothstep(.033,.073,branches), smoothstep(.016,.043,horizontal));
	sky = mix(vec3(.033,.031,.067), sky, lead * mix(.69,1.0,step(.008,cracks)));
	ALBEDO = sky * brightness;
}
