shader_type canvas_item;
render_mode unshaded;

// Итоговая обработка кадра для «Тихого Брода»:
// единая сетка пикселей, дизеринг, зерно, холодные тени, тёплое свечение фонаря.
// Параметры brightness и saturation задаются из brod_walk.gd (панель камеры).

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float brightness = 1.0;
uniform float saturation = 1.0;

// Размер сетки задаётся по КОРОТКОЙ стороне экрана, поэтому в портрете и
// в ландшафте пиксель выглядит одинаково. 0 выключает пикселизацию.
uniform float pixel_short_side : hint_range(0.0, 720.0, 1.0) = 360.0;
uniform float levels : hint_range(3.0, 16.0, 1.0) = 10.0;
uniform float dither_strength : hint_range(0.0, 2.0) = 0.55;
uniform float grain : hint_range(0.0, 0.1) = 0.018;
uniform float vignette : hint_range(0.0, 1.0) = 0.45;
uniform float lantern_glow : hint_range(0.0, 3.0) = 1.25;
uniform vec3 shadow_tint = vec3(0.93, 1.0, 1.07);

float bayer4(ivec2 p) {
	const float m[16] = float[16](
		0.0, 8.0, 2.0, 10.0,
		12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0,
		15.0, 7.0, 13.0, 5.0);
	return m[(p.x & 3) + (p.y & 3) * 4] / 16.0 - 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 screen_px = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 grid = screen_px;
	vec2 at = SCREEN_UV;
	vec2 cell = floor(FRAGCOORD.xy);
	if (pixel_short_side > 0.5) {
		float cell_px = max(min(screen_px.x, screen_px.y) / pixel_short_side, 1.0);
		grid = screen_px / cell_px;
		cell = floor(SCREEN_UV * grid);
		at = (cell + 0.5) / grid;
	}
	// Усреднение 4 точек внутри клетки, чтобы не было «лесенки».
	vec2 tap = 0.25 / grid;
	vec3 base = textureLod(scene_color, at + vec2(-tap.x, -tap.y), 0.0).rgb;
	base += textureLod(scene_color, at + vec2(tap.x, -tap.y), 0.0).rgb;
	base += textureLod(scene_color, at + vec2(-tap.x, tap.y), 0.0).rgb;
	base += textureLod(scene_color, at + vec2(tap.x, tap.y), 0.0).rgb;
	base *= 0.25;

	vec3 near_light = textureLod(scene_color, at, 3.0).rgb;
	vec3 soft_light = textureLod(scene_color, at, 5.0).rgb;
	// Светятся только ЯРКИЕ тёплые пиксели (фонарь, окна). Без порога по яркости
	// светился любой оранжевый предмет, например плащ Миры.
	float lamp_bright = smoothstep(.60, .85, max(near_light.r, max(near_light.g, near_light.b)));
	float halo_bright = smoothstep(.45, .70, max(soft_light.r, max(soft_light.g, soft_light.b)));
	float warm = max(near_light.r - near_light.b * 1.35 - .11, 0.0) * lamp_bright;
	float halo = max(soft_light.r - soft_light.b * 1.22 - .048, 0.0) * halo_bright;
	vec3 glow = vec3(1.0, .57, .26) * (warm * .55 + halo * .47) * lantern_glow;
	float corners = smoothstep(.34, .72, length((at - .5) * vec2(1.04, .92)));
	vec3 graded = (base + glow) * (1.0 - corners * vignette);

	float luma = dot(graded, vec3(.2126, .7152, .0722));
	graded *= mix(shadow_tint, vec3(1.0), smoothstep(.05, .45, luma));
	vec3 color = clamp(mix(vec3(luma), graded, saturation) * brightness, vec3(0.0), vec3(1.0));

	float d = bayer4(ivec2(cell)) * dither_strength / levels;
	color = floor(clamp(color + d, 0.0, 1.0) * (levels - 1.0) + .5) / (levels - 1.0);
	color += (hash(cell + floor(TIME * 12.0)) - .5) * grain;

	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
