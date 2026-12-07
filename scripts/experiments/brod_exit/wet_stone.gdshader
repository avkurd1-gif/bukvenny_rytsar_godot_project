shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 lantern_position;
uniform vec3 ink_position;
uniform float warmth = 1.0;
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
	float broad = grain(p * 4.1 + world_position.y * 1.83);
	float fine = grain(p * 41.0 + world_position.y * 12.1);
	float damp = smoothstep(.22, .76, grain(p * 1.9));
	float top_mask = smoothstep(-.05, .70, top_face);
	float seam = smoothstep(.12, .50, min(block_uv.x, 1.0 - block_uv.x));
	float green = smoothstep(.70, .92, grain(p * 8.0)) * (1.0 - damp * .48);
	vec3 dark_slate = vec3(.136, .137, .188);
	vec3 blue_slate = vec3(.326, .331, .390);
	vec3 stone = mix(dark_slate, blue_slate, broad * .71 + fine * .29);
	stone *= mix(vec3(.76), stone_color * 1.25, .48);
	stone *= mix(.86, 1.07, top_mask) * mix(1.0 - ambient_contact * .21, 1.0, seam);
	stone = mix(stone, vec3(.097, .127, .081), green * .48);
	ALBEDO = stone * (1.06 - damp * .29);
	ROUGHNESS = mix(.87, .28, damp * top_mask * min(reflection_strength, 1.0));
	SPECULAR = .54 * min(reflection_strength, 1.35);
	vec3 roughness_normal = vec3(grain((p + vec2(.021, 0.0)) * 41.0) - fine, 0.0,
		grain((p + vec2(0.0, .021)) * 41.0) - fine);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(roughness_normal, 0.0)).xyz * .095);
	vec3 to_lamp = world_position - lantern_position;
	vec3 to_ink = world_position - ink_position;
	float warm_wet = exp(-length(to_lamp.xz * vec2(.60, .24))) * damp * (.35 + fine * .65);
	float ink_wet = exp(-length(to_ink.xz * vec2(.92, .57))) * damp * (.35 + broad * .65);
	EMISSION = stone * vec3(.105, .094, .123) + reflection_strength * top_mask * (
		warm_wet * vec3(.40, .106, .016) * .50 * warmth + ink_wet * vec3(.29, .012, .22) * .60 * magic
		+ vec3(.022, .027, .048) * damp * fine);
}
