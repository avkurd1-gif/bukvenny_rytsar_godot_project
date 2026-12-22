shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D sky : source_color, filter_nearest, repeat_disable;

uniform bool lake_air = false;
uniform float moon_lift = 0.0;
uniform vec2 moon_uv;
varying float opening_extension;

float cell_value(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031, .11369, .13787));
	v += dot(v,v.yzx + 19.19);
	return fract((v.x+v.y)*v.z);
}

float cloud_at(vec2 uv) {
	vec2 g = floor(uv);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(uv));
	vec4 rnd = vec4(cell_value(g),cell_value(g+vec2(1.,0.)),cell_value(g+vec2(0.,1.)),cell_value(g+vec2(1.)));
	return mix(mix(rnd.x,rnd.y,f.x), mix(rnd.z,rnd.w,f.x),f.y);
}

void vertex() {
	opening_extension = 0.0;
	if (lake_air) {
		opening_extension = (1.0 - smoothstep(.035, .44, abs(INV_VIEW_MATRIX[2].y))) * 3.15;
		// Keep the waterline in place while the same forest backdrop
		// fills the vertical field of view of the opening camera.
		VERTEX.y += (VERTEX.y + 3.25) * opening_extension;
	}
}

void fragment() {
	ALBEDO = texture(sky, vec2(UV.x, UV.y * (125.0 / 576.0))).rgb * vec3(.72, .77, .94);
	ALPHA = 1.0 - smoothstep(.30, .70, UV.y);
	if (lake_air) {
		float original_y = 1.0 - (1.0 - UV.y) * (1.0 + opening_extension);
		vec2 uv = vec2(UV.x, max(0.0, original_y) * (125.0 / 576.0));
		vec2 soft = 1.45 / vec2(textureSize(sky, 0));
		vec3 forest = texture(sky, uv).rgb * .42
			+ texture(sky, uv + soft * vec2(.84, .74)).rgb * .29
			+ texture(sky, uv - soft * vec2(.90, .64)).rgb * .29;
		ALBEDO = mix(forest * vec3(.66, .72, .87), vec3(.097, .112, .16),
			smoothstep(.10, .78, original_y) * .77);
		if (opening_extension > .0) {
			float skyline = smoothstep(-.054, .16, original_y);
			ALBEDO = mix(vec3(.048, .073, .125), ALBEDO, skyline);
		}
		// Light the air behind the canopy. Keep the tree silhouettes dark.
		vec2 cloud_uv = vec2(UV.x*10.+TIME*.008,original_y*3.35);
		float cloud = cloud_at(cloud_uv)*.58+cloud_at(cloud_uv*2.36)*.28+cloud_at(cloud_uv*4.77)*.14;
		float zenith = 1.-smoothstep(-.168,.064,original_y);
		float haze = exp(-abs(UV.x-moon_uv.x)*4.0+min(0.,original_y)*.88);
		ALBEDO += vec3(.134,.216,.351)*zenith*(.34+cloud*.98)*(.30+.89*haze);
		float sky_value = dot(forest, vec3(.2126, .7152, .0722));
		float through_trees = smoothstep(.032, .22, sky_value);
		vec2 halo = (vec2(UV.x, original_y) - moon_uv) * vec2(3.35, 3.8);
		float above_shore = 1.0 - smoothstep(.29, .60, original_y);
		ALBEDO += vec3(.16,.27,.39) * exp(-dot(halo, halo)) * through_trees * above_shore * moon_lift;
		ALPHA = (1.0 - smoothstep(.30, .70, original_y)) * .78;
	}
}
