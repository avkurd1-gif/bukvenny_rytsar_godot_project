shader_type canvas_item;
render_mode unshaded;
uniform float fill_ratio : hint_range(0.0,1.0) = 1.0;
uniform float hit : hint_range(0.0,1.0) = 0.0;

void fragment() {
	vec2 p = UV * vec2(280.,76.);
	vec2 uv = UV * vec2(1.,.5);
	vec4 empty_bar = texture(TEXTURE,uv);
	vec4 full_bar = texture(TEXTURE,uv+vec2(0.,.5));
	float tip = 51. + 209.*fill_ratio + 12.*smoothstep(.96,1.,fill_ratio);
	float filled = (1.-smoothstep(tip-.6,tip+.6,p.x))*step(.0001,fill_ratio);
	vec4 tint = mix(empty_bar,full_bar,filled);
	float red = clamp((full_bar.r-empty_bar.r)*3.,0.,1.)*filled;
	float ripple = sin(.054*p.x+.15*p.y-2.6*TIME);
	float edge = (1.-smoothstep(.1,2.4,abs(tip-p.x)))*(1.-smoothstep(.96,1.,fill_ratio));
	tint.rgb += red*vec3(1.,.48,.29)*(.048*ripple+.5*edge);
	if (fill_ratio > 0. && fill_ratio < .25) {
		float beat = .5-.5*cos(3.927*TIME);
		tint.rgb += beat*(red*vec3(.31,.10,.045)+vec3(.13,.01,.01)*tint.r);
	}
	float shield = 1.-smoothstep(51.,55.,p.x);
	tint.rgb = mix(tint.rgb,vec3(1.,.78,.41),hit*shield*.62);
	tint.rgb += hit*shield*.32*tint.rgb;
	COLOR = tint;
}
