shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://scripts/experiments/slovozhor_diorama/ruins_haze.gdshaderinc"

uniform float strength = .17;
uniform bool rising_ink = false;
varying vec3 world;

float mist_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0), vec2(1), fract(p));
	vec4 k = vec4(i.x + 123.7 * i.y) + vec4(0, 1, 123.7, 124.7);
	vec4 r = fract(sin(k * 12.9898) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (rising_ink) {
		float rise = 1.0 - UV.y;
		vec2 p = vec2(world.x * 2.73 + rise * .49, rise * 3.82 - TIME * .49 + world.z * .64);
		float wisps = mist_noise(p) * .66 + mist_noise(p * 2.17 + 12.0) * .34;
		float wander = sin(TIME * .54 + rise * 4.28 + world.z) * rise * .21;
		float drift_axis = (UV.x - .50 + wander) / (.21 + rise * .24);
		float stem = exp(-drift_axis * drift_axis);
		float edge = smoothstep(0.0, .17, UV.x) * (1.0 - smoothstep(.83, 1.0, UV.x));
		float opacity = stem * edge * smoothstep(0.0, .14, rise) * (1.0 - smoothstep(.31, 1.0, rise));
		vec2 drift = vec2(9.*UV.x + .21*sin(TIME*1.52 + rise*3. + world.x), rise * 3. - .48*TIME);
		vec2 seed = floor(drift);
		float spark = fract(sin(dot(seed,vec2(12.37,58.4)))*4154.27);
		float mote = (1.-smoothstep(.007,.060,length(fract(drift)-.5))) * step(.84,spark);
		mote *= edge * (1.-smoothstep(.32,.89,rise)) * smoothstep(.02,.17,rise);
		ALBEDO = mix(mix(vec3(.69,.053,.108),vec3(.28,.039,.074),rise),vec3(1.,.34,.40),mote);
		ALPHA = opacity * (smoothstep(.23, .74, wisps)+mote*.31) * strength + mote*strength*.90;
	} else {
		vec2 p = vec2(world.x * .58 + TIME * .14, world.y * 1.55 + world.z * .37);
		float vapor = mist_noise(p) * .65 + mist_noise(p * 2.31 - vec2(TIME * .24, 8)) * .35;
		float edges = smoothstep(.0, .24, UV.x) * (1.0 - smoothstep(.76, 1.0, UV.x));
		float ribbon_axis = (UV.y - .67 + (vapor - .5) * .50) / .23;
		float wisp = exp(-ribbon_axis * ribbon_axis);
		ALBEDO = ruins_haze_tint(-world.z);
		ALPHA = edges * wisp * smoothstep(.19, .78, vapor) * strength;
	}
}
