shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float strength = 1.0;

float dust(vec2 uv, float scale, float speed) {
	vec2 cell=uv*vec2(scale,scale*5.4) + vec2(.58*sin(TIME*.21+uv.y*5.6),TIME*speed);
	vec2 seed=floor(cell);
	vec3 v=fract(seed.xyx*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	float h=fract((v.x+v.y)*v.z);
	vec2 at=fract(cell)-vec2(.24+.52*fract(h*19.),.27+.48*fract(h*91.));
	float dot_size=1.-smoothstep(.007,.053,length(at));
	return dot_size * step(.84,h) * (.76+.24*cos(TIME+6.28*h));
}

void fragment() {
	float edge = 1.0 - smoothstep(.08,.51,abs(UV.x-.50));
	float haze = .65 + .20 * sin(UV.y * 11.0 + UV.x * 12.0 + TIME * .28) + .12 * cos(UV.x * 51.0);
	float length_mask = smoothstep(0.0,.13,UV.y) * (1.0 - smoothstep(.41,1.0,UV.y));
	float motes=dust(UV,12.,.43)+dust(UV,8.,-.18);
	ALBEDO = mix(vec3(.24,.42,.78),vec3(.84,.9,1.),min(motes,1.));
	ALPHA = edge * length_mask * (haze*.50+motes*1.2) * strength;
}
