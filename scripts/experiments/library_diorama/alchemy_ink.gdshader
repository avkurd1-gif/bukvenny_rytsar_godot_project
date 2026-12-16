shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool specimen = false;
uniform float glow = 1.0;

void fragment() {
	vec2 p = floor(UV * vec2(110.0, 78.0)) / vec2(110.0, 78.0);
	float curl = sin(p.x * 19.0 + sin(p.y * 10.0 + TIME * .66) * 2.1 - TIME * .89);
	curl *= cos(p.y * 24.0 - p.x * 3.0 - TIME * .96);
	float streak = smoothstep(.25, .77, curl);
	float rim = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 3.0);
	ALBEDO = mix(vec3(.028,.005,.043), vec3(.11,.012,.16), streak);
	ROUGHNESS = specimen ? .32 : .22;
	METALLIC = specimen ? .27 : .10;
	EMISSION = glow * (specimen ? vec3(.10,.012,.20) * (rim * .55 + streak * .29) :
		vec3(.63,.036,.95) * (rim * .42 + streak * .37 + .24));
}
