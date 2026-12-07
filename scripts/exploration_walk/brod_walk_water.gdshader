shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D reflection_view : source_color, filter_linear;
uniform vec3 lantern_position;
uniform bool ink = false;
uniform vec2 step_uv = vec2(-1.0);
uniform float step_age = 1.0;
uniform float seed = 0.0;
varying vec3 world;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise_at(vec2 at) {
	vec2 cell = floor(at);
	vec2 sub = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), sub.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), sub.x), sub.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 shore = (UV - vec2(.5)) * vec2(128.0 / 56.0, 128.0 / 53.0);
	float angle = atan(shore.y, shore.x);
	float boundary = 1.0 + .13 * sin(angle * 3.0) + .09 * cos(angle * 7.0) + .035 * sin(angle * 13.0);
	float distance_to_bank = length(shore) / boundary;
	if (distance_to_bank > 1.0) { discard; }
	vec2 pixel = floor(world.xz * 34.0) / 34.0;
	float water_a = noise_at(pixel * 5.2 + vec2(TIME * .08, -TIME * .054));
	float water_b = noise_at(pixel * 5.2 + vec2(13.4, 8.2));
	vec3 normal = normalize(vec3((water_a - .5) * .11, 1.0, (water_b - .5) * .11));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world);
	float fresnel = .06 + .62 * pow(1.0 - clamp(dot(to_eye, normal), 0.0, 1.0), 3.0);
	vec3 base = mix(vec3(.07, .12, .16), vec3(.29, .39, .45), .31 + fresnel + .20 * water_b);
	if (ink) {
		base = mix(vec3(.054, .025, .086), vec3(.18, .102, .23), .27 + fresnel + .12 * water_b);
	} else {
		vec2 mirrored = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
		vec4 reflection = texture(reflection_view, mirrored + (vec2(water_a, water_b) - .5) * .009);
		vec3 frontage = reflection.rgb * vec3(.88, 1.07, 1.40) + vec3(.016, .030, .055);
		base = mix(base, frontage, reflection.a * (.35 + .46 * fresnel));
	}
	vec3 to_lamp = lantern_position - world;
	float specular = max(dot(reflect(-normalize(to_lamp), normal), to_eye), 0.0);
	float lamp = pow(specular, 18.0) * .56 + pow(specular, 97.0) * .82;
	float bands = noise_at(pixel * vec2(22.0, 3.6) + vec2(TIME * .85, seed));
	base += vec3(1.0, .61, .26) * lamp * (.38 + bands * .62) / (1.0 + .044 * dot(to_lamp, to_lamp));
	vec2 landing = vec2(.28 * sin(seed + TIME * .37), .23 * cos(seed + TIME * .29));
	float spread = fract(TIME * .64 + seed);
	float rain = 1.0 - smoothstep(.016, .045, abs(length(shore - landing) - spread * .39));
	base += vec3(.17, .26, .39) * rain * (1.0 - spread) * .52;
	float ring = 1.0 - smoothstep(.019, .064, abs(length((UV - step_uv) * 2.0) - step_age * .67));
	base += vec3(.35, .51, .69) * ring * (1.0 - step_age);
	ALBEDO = mix(base, base * .66, smoothstep(.87, 1.0, distance_to_bank));
}
