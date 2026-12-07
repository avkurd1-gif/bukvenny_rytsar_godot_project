shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 lantern_position;
uniform vec3 ink_position;
uniform float warmth = 1.0;
uniform float moonlight = 1.0;
uniform float magic = 1.0;
uniform float reflection_strength = 1.0;
uniform float ambient_contact = .85;
varying vec3 world_position;
varying vec3 stone_color;
varying float top_face;
varying vec2 block_uv;

float grain(vec2 p) {
	vec2 base = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	vec4 phase = vec4(dot(base, vec2(127.1, 311.7)));
	vec4 values = fract(sin(phase + vec4(0, 127.1, 311.7, 438.8)) * 43758.54);
	return mix(mix(values.x, values.y, f.x), mix(values.z, values.w, f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	stone_color = COLOR.rgb;
	top_face = NORMAL.y;
	block_uv = UV;
}

void fragment() {
	vec2 p = world_position.xz;
	float broad = grain(p * 7.3 + world_position.y * 2.86);
	float fine = grain(p * 49.0 + world_position.y * 14.1);
	float porous = grain(p * 23.0);
	float damp = smoothstep(.16, .91, grain(p * vec2(2.4, 1.7)) * .69 + stone_color.b * .41);
	float top_mask = smoothstep(-.07, .79, top_face);
	vec2 to_edge = min(block_uv, 1.0 - block_uv);
	float bevel = smoothstep(.025, .24, min(to_edge.x, to_edge.y));
	float seam = 1.0 - bevel;
	float fissure = 1.0 - smoothstep(.017, .080, abs(fract(dot(p, vec2(2.6, 3.72)) + broad * .32) - .50));
	fissure *= smoothstep(.57, .81, porous) * bevel;
	float moss = seam * smoothstep(.47, .77, grain(p * 11.6 + 17.0)) * (.63 + fine * .37);
	vec3 stone = mix(vec3(.112, .109, .130), vec3(.335, .311, .349), broad * .46 + fine * .28 + porous * .26);
	stone *= mix(.71, 1.25, stone_color.r);
	stone += mix(vec3(.008, -.005, .020), vec3(.031, .019, -.008), stone_color.g);
	stone *= mix(.73, 1.10, top_mask) * (1.0 - (seam * .23 + fissure * .29) * ambient_contact);
	stone = mix(stone, mix(vec3(.097, .101, .053), vec3(.212, .218, .103), fine), moss * .68);
	ALBEDO = stone * (1.08 - damp * .22);
	ROUGHNESS = mix(.76 + porous * .19, .23 + fine * .20, damp * top_mask * min(reflection_strength, 1.0));
	SPECULAR = .50 * min(reflection_strength, 1.30);
	vec3 grain_normal = vec3(grain((p + vec2(.015, 0.0)) * 49.0 + world_position.y * 14.1) - fine, 0.0,
		grain((p + vec2(0.0, .015)) * 49.0 + world_position.y * 14.1) - fine);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(grain_normal, 0.0)).xyz * (.17 + porous * .23));

	vec3 facet = normalize(vec3(-grain_normal.x * .21, .94, -grain_normal.z * .21));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world_position);
	vec3 lamp = lantern_position - world_position;
	vec3 ink = ink_position - world_position;
	float warm_wet = pow(max(dot(reflect(-normalize(lamp), facet), eye), 0.0), 6.5 + fine * 12.0)
		* exp(-length(lamp.xz * vec2(.40, .18)));
	float ink_wet = pow(max(dot(reflect(-normalize(ink), facet), eye), 0.0), 5.5 + fine * 6.0)
		* exp(-length(ink.xz * vec2(.64, .30)));
	// Broken highlights from the rough film of water between the sharper reflections.
	vec2 toward_eye = normalize((CAMERA_POSITION_WORLD - lantern_position).xz);
	vec2 along_road = vec2(toward_eye.y, -toward_eye.x);
	vec2 lamp_span = vec2(dot(-lamp.xz, along_road), dot(-lamp.xz, toward_eye) - 2.45);
	float lamp_film = exp(-length(lamp_span * vec2(1.48, .46)));
	vec2 ink_span = vec2(dot(-ink.xz, along_road), dot(-ink.xz, toward_eye) - 1.10);
	float ink_film = exp(-length(ink_span * vec2(1.68, .69)));
	warm_wet += lamp_film * (.10 + porous * .49);
	ink_wet += ink_film * (.08 + porous * .36);
	float blue_wet = pow(max(dot(reflect(-normalize(vec3(-.25, .48, -.82)), facet), eye), 0.0), 15.0);
	vec3 wet = warm_wet * vec3(1.00, .43, .079) * .89 * warmth
		+ ink_wet * vec3(.74, .040, .42) * .94 * magic
		+ blue_wet * vec3(.19, .25, .44) * .26 * moonlight;
	EMISSION = stone * vec3(.080, .069, .089)
		+ wet * reflection_strength * top_mask * damp * (.20 + fine * fine * .80) * (1.0 - moss * .85);
}
