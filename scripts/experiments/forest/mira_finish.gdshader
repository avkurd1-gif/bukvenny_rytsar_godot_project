shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// Освещение Миры по образцу stand_finish.gdshader рыцаря:
// карта рельефа (RG = нормаль, B = металл, A = золото), ключевой свет, тёплый свет фонаря.
// В отличие от рыцаря, константы подобраны под коричневую ткань: шейдер рыцаря
// сдвигает ткань в синий и обесцвечивает плащ Миры.
// ВНИМАНИЕ: шейдер не запускался в Godot, проверьте в редакторе.

uniform sampler2D frames : source_color, filter_nearest, repeat_disable;
uniform sampler2D relief_map : filter_linear, repeat_disable;
uniform vec4 frame_rect;          // x, y, w, h текущего кадра в UV атласа
uniform vec2 texel;
uniform vec3 key_direction = vec3(-.5200, .6293, .5775);
uniform bool flipped = false;     // Sprite3D.flip_h: нормали по X зеркалятся
uniform float volume = 1.0;
uniform float curvature = .90;
uniform float contrast = .55;
uniform float shading_mix = .75;
uniform float soft_top = .10;
uniform float rim_light = .60;
uniform float moon_light = 1.0;
uniform float lantern_warmth = 0.0;
uniform vec2 warm_side = vec2(0.0);
uniform vec4 warm_color : source_color = vec4(1.0, .68, .31, 1.0);
uniform vec4 tint : source_color = vec4(1.0);
// Общая яркость Миры в ночной сцене (у рыцаря тёмная броня, у Миры светлая ткань).
uniform float exposure : hint_range(0.3, 1.5) = .78;

float local_alpha(vec2 uv) {
	vec2 lo = step(frame_rect.xy, uv);
	vec2 hi = step(uv, frame_rect.xy + frame_rect.zw - texel * .25);
	return texture(frames, uv).a * lo.x * lo.y * hi.x * hi.y;
}

void fragment() {
	vec4 paint = texture(frames, UV);
	vec2 frame_uv = (UV - frame_rect.xy) / frame_rect.zw;
	vec2 surface_uv = clamp(UV, frame_rect.xy + texel * .5, frame_rect.xy + frame_rect.zw - texel * .5);
	vec4 surface = texture(relief_map, surface_uv);
	float gold = surface.a;
	float metal = max(surface.b, gold);

	// При flip_h UV зеркалятся, а нормаль в карте записана для неотражённого кадра.
	vec2 slope = (surface.rg * 2.0 - 1.0) * volume * curvature;
	if (flipped) {
		slope.x = -slope.x;
	}
	vec3 normal = normalize(vec3(slope, 1.0));
	float key = clamp(dot(normal, normalize(key_direction)), 0.0, 1.0);
	float top = 1.0 - smoothstep(.18, .95, frame_uv.y);

	vec3 shadow = mix(vec3(.70, .70, .84), vec3(.76, .64, .46), gold);
	vec3 local_key = mix(vec3(1.04, 1.0, .96), vec3(1.03, .93, .73), gold);
	local_key *= mix(vec3(1.0), vec3(1.18, 1.05, .90), lantern_warmth);
	vec3 shading = mix(shadow, local_key, smoothstep(.12, .96, key));
	float body = .93 + (key - .49) * contrast * volume;
	vec3 color = paint.rgb * body * mix(vec3(1.0), shading, shading_mix);
	color += paint.rgb * key * top * soft_top;
	// Редкие металлические детали (пуговицы) получают немного блеска.
	color += vec3(.97, .68, .28) * pow(key, 12.0) * metal * .22;

	// Кромка света на внешнем пикселе силуэта со стороны ключевого света.
	vec2 edge_dir = vec2(key_direction.x, -key_direction.y) * 1.32;
	if (flipped) {
		edge_dir.x = -edge_dir.x;
	}
	float edge = (1.0 - local_alpha(UV + texel * edge_dir)) * paint.a;
	color += vec3(.207, .273, .407) * edge * rim_light * (.20 + top * .23) * .6;

	vec2 warm_dir = flipped ? vec2(-warm_side.x, warm_side.y) : warm_side;
	float warm_edge = (1.0 - local_alpha(UV + texel * warm_dir * 1.36)) * paint.a;
	color += warm_color.rgb * warm_edge * lantern_warmth * .12;

	ALBEDO = color * tint.rgb * mix(.79, 1.0, moon_light) * exposure;
	ALPHA = paint.a;
	ALPHA_SCISSOR_THRESHOLD = .45;
}
