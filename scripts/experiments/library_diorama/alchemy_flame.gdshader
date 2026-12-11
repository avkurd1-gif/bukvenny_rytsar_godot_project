shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float intensity = 1.0;

void fragment() {
	vec2 p = floor(UV * vec2(65.0, 100.0)) / vec2(65.0, 100.0);
	float h = 1.0 - p.y;
	float whip = sin(h * 10.0 - TIME * 3.8) * h * .10 + sin(h * 22.0 + TIME * 2.4) * .028;
	float width = mix(.29, .017, pow(h, .69));
	float d = abs(p.x - .5 - whip);
	float tongue = 1.0 - smoothstep(width * .36, width, d);
	float filament = 1.0 - smoothstep(.012, .046, abs(p.x - .5 + whip * 1.3 - h * .095));
	float heat = tongue * (.48 + .52 * (1.0 - h));
	heat *= smoothstep(.03, .14, h) * (1.0 - smoothstep(.79, .98, h));
	float glow = exp(-d * 14.0) * sin(PI * h) * (1.0 - h) * .31;
	ALBEDO = mix(vec3(.39,.025,.79), vec3(.98,.51,1.0), smoothstep(.25, .89, heat));
	ALPHA = (heat + glow + filament * .16 * smoothstep(.34,.58,h) * (1.0 - smoothstep(.74,.97,h))) * intensity;
}
