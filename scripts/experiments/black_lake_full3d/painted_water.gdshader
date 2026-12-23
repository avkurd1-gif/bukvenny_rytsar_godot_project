shader_type spatial;
// The painting is projected onto the flat lake from the home camera position.
render_mode ambient_light_disabled, specular_disabled, fog_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wave_strength : hint_range(0.0, 2.0) = 0.45;
uniform float wave_speed : hint_range(0.0, 2.0) = 0.55;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)),
		dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// Height of three crossing wave trains plus soft noise, in world units (metres).
float wave_height(vec2 p, float t) {
	float h = 0.45 * sin(dot(p, vec2(0.55, 1.90)) + t * 1.70);
	h += 0.30 * sin(dot(p, vec2(-1.35, 2.35)) + t * 2.30);
	h += 0.20 * sin(dot(p, vec2(2.60, 1.10)) - t * 1.45);
	h += 0.70 * (noise(p * vec2(0.9, 1.8) + t * vec2(0.20, 0.55)) - 0.5);
	return h;
}

// Position in the painting of a point on the lake, seen from the home camera.
vec2 painting_uv(vec2 p) {
	float z = max(-p.y, 1.0);
	vec2 px = vec2(887.0 + p.x * 1536.0 / z, 268.0 + 4.0 * 1536.0 / z);
	vec2 uv = px / vec2(1774.0, 887.0);
	// Past the painted edges keep repeating open water, not the banks or the moon path.
	if (uv.x < 0.0 || uv.x > 1.0) {
		float f = mod(px.x - 560.0, 800.0);
		uv.x = (560.0 + min(f, 800.0 - f)) / 1774.0;
	}
	if (uv.y > 1.0) {
		uv.y = 2.0 - uv.y;
	}
	uv.y = max(uv.y, 0.33);
	return uv;
}

void fragment() {
	vec2 p = world.xz;
	float t = TIME * wave_speed;
	// Waves fade far away, where they would only flicker.
	float near = 1.0 - smoothstep(30.0, 140.0, -p.y);
	const float STEP = 0.06;
	float h = wave_height(p, t);
	vec2 slope = vec2(wave_height(p + vec2(STEP, 0.0), t) - h, wave_height(p + vec2(0.0, STEP), t) - h) / STEP;
	slope *= near * wave_strength;

	// Transparency: the painted stones on the bed stay visible and bend under the waves.
	vec3 bed = texture(paint, painting_uv(p + slope * 0.10)).rgb;
	// Surface: the painted highlights swing much further than the bed below them.
	vec3 top = texture(paint, painting_uv(p + slope * vec2(0.34, 0.20))).rgb;
	float shine = smoothstep(0.30, 0.75, dot(top, vec3(0.30, 0.45, 0.25)));
	vec3 c = mix(bed, top, shine);

	// Moving net of light on the bed, strongest in the clear water close to us.
	float a = noise(p * 2.2 + slope * 0.25 + t * vec2(0.35, 0.20));
	float b = noise(p * 2.2 - slope * 0.25 - t * vec2(0.25, 0.30) + 7.3);
	float net = pow(1.0 - abs(a - b), 9.0) * (1.0 - smoothstep(12.0, 30.0, -p.y));
	c += vec3(0.010, 0.060, 0.085) * net * smoothstep(0.01, 0.20, c.b);

	// Wave faces turned to the sky catch a little moonlight, the others darken.
	float facing = clamp(slope.y * 0.55 + slope.x * 0.20, -1.0, 1.0);
	c *= 1.0 + facing * 0.20;
	c += vec3(0.05, 0.07, 0.13) * pow(max(facing, 0.0), 2.0);
	ALBEDO = c;
}

#include "res://scripts/experiments/black_lake_full3d/painted_light.gdshaderinc"
