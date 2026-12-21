shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(.38,.47,.64);
uniform float strength = .28;
uniform float wind = .085;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

float random_value(vec2 q){
	vec3 key=fract(q.xyx*vec3(.1031,.11369,.13787));
	key+=dot(key,key.yzx+19.19);
	return fract((key.x+key.y)*key.z);
}

float cloud(vec2 q){
	vec2 i=floor(q);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(q));
	return mix(mix(random_value(i),random_value(i+vec2(1,0)),f.x),
		mix(random_value(i+vec2(0,1)),random_value(i+vec2(1)),f.x),f.y);
}

void fragment() {
	vec2 p=vec2(world.x*.61+world.z*.19,world.y*2.7+world.z*.73);
	float time=TIME*wind;
	float banks=cloud(p+vec2(time,0.))*.65 + cloud(p*2.09-vec2(time*.67,5.))*.35;
	float band=(UV.y-.59+(banks-.5)*.49)/.27;
	float taper=smoothstep(0.,.26,UV.x)*(1.-smoothstep(.74,1.,UV.x));
	taper*=smoothstep(.0,.13,UV.y)*(1.-smoothstep(.83,1.,UV.y));
	ALBEDO=tint*(.81+.34*banks);
	ALPHA=strength*taper*exp(-band*band)*smoothstep(.12,.75,banks);
}
