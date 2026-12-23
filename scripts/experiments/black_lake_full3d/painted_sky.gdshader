shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D around : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float z = max(-world.z, 40.0);
	vec2 px = vec2(887.0 + world.x * 1536.0 / z, 268.0 - (world.y - 4.0) * 1536.0 / z);
	vec2 uv = px / vec2(1774.0, 887.0);
	uv.y = clamp(uv.y, 0.002, 0.33);
	float outside = smoothstep(-0.03, 0.03, max(-uv.x, uv.x - 1.0) + 0.03);
	vec2 folded = vec2(1.0 - abs(1.0 - mod(uv.x, 2.0)), uv.y);
	ALBEDO = mix(texture(paint, uv).rgb, texture(around, folded).rgb, outside);
}
