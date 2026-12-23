shader_type spatial;
// Unlit: the light is already painted. Only the water glints move.
render_mode unshaded, cull_disabled, depth_draw_always;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform float ripple = 1.0;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)),
		dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// Past the painted edge the art continues as its own mirror image.
vec2 mirrored(vec2 uv) {
	return 1.0 - abs(1.0 - mod(uv, 2.0));
}

void fragment() {
	float water = smoothstep(0.33, 0.40, UV.y) * (1.0 - smoothstep(0.80, 0.90, UV.y))
		* (1.0 - smoothstep(0.24, 0.34, abs(UV.x - 0.5)));
	vec2 wave = vec2(noise(UV * vec2(40.0, 190.0) + TIME * vec2(0.3, 0.8)) - 0.5, 0.0);
	vec4 c = texture(paint, mirrored(UV + wave * 0.004 * water * ripple));
	float glint = noise(UV * vec2(61.0, 245.0) + TIME * vec2(-0.47, 1.05)) - 0.5;
	c.rgb *= 1.0 + water * ripple * smoothstep(0.02, 0.35, c.b) * glint * 0.5;
	if (c.a < 0.02) {
		discard;
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
