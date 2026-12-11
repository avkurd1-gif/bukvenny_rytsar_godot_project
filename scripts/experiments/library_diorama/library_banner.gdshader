shader_type spatial;
render_mode cull_disabled;

void fragment() {
	vec2 p = UV - vec2(.5,.0);
	if (UV.y > .83 + (1.0-abs(p.x)*2.0)*.16) { discard; }
	vec2 uv = floor(UV * vec2(83.,142.))/vec2(83.,142.);
	float folds = .70 + .17 * sin(uv.x*32.) + .10*cos(uv.x*77.);
	float trim = step(.436,abs(p.x)) - step(.471,abs(p.x));
	float binding = step(.49, UV.y) * (1.0-step(.514,UV.y)) * (1.0-step(.22,abs(p.x)));
	float book = 1.0 - step(.023,abs(p.y - .37 - abs(p.x)*.34));
	book *= step(abs(p.x),.24);
	float spine = step(abs(p.x),.024)*smoothstep(.64,.60,p.y)*smoothstep(.33,.36,p.y);
	ALBEDO = mix(vec3(.176,.025,.225) * folds, vec3(.56,.29,.097), clamp(trim + binding + book + spine,0.,1.));
	ROUGHNESS = .91;
}
