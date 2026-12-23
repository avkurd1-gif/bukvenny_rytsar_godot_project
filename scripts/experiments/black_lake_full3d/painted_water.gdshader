shader_type spatial;
// The painting is projected onto the flat lake from the home camera position.
render_mode ambient_light_disabled, specular_disabled, fog_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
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

void fragment() {
	float z = max(-world.z, 1.0);
	vec2 px = vec2(887.0 + world.x * 1536.0 / z, 268.0 + 4.0 * 1536.0 / z);
	vec2 uv = px / vec2(1774.0, 887.0);
	uv.y = clamp(uv.y, 0.33, 2.0);
	// Past the painted edges keep repeating open water, not the banks or the moon path.
	if (uv.x < 0.0 || uv.x > 1.0) {
		float t = mod(px.x - 560.0, 800.0);
		uv.x = (560.0 + min(t, 800.0 - t)) / 1774.0;
	}
	if (uv.y > 1.0) {
		uv.y = 2.0 - uv.y;
	}
	float wave = noise(world.xz * vec2(1.3, 2.6) + TIME * vec2(0.25, 0.7)) - 0.5;
	vec3 c = texture(paint, uv + vec2(wave * 0.004, 0.0)).rgb;
	float glint = noise(world.xz * vec2(3.0, 7.0) + TIME * vec2(-0.5, 1.0)) - 0.5;
	ALBEDO = c * (1.0 + smoothstep(0.02, 0.35, c.b) * glint * 0.45);
}

#include "res://scripts/experiments/black_lake_full3d/painted_light.gdshaderinc"
