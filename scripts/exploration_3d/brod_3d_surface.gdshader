shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.4, 0.4, 0.4, 1.0);
uniform int surface_kind = 0;
uniform float finish_roughness = 0.8;
varying vec3 world_position;
varying vec3 world_normal;

float hash_cell(vec2 cell) {
	vec3 point = fract(vec3(cell.xyx) * 0.1031);
	point += dot(point, point.yzx + 33.33);
	return fract((point.x + point.y) * point.z);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(
		mix(hash_cell(cell), hash_cell(cell + vec2(1, 0)), t.x),
		mix(hash_cell(cell + vec2(0, 1)), hash_cell(cell + vec2(1, 1)), t.x),
		t.y
	);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 facing = abs(normalize(world_normal));
	vec2 planar = world_position.xz;
	if (facing.y < 0.66) {
		planar = vec2(facing.x > facing.z ? world_position.z : world_position.x, world_position.y);
	}
	vec2 fibers = surface_kind == 2 ? planar * vec2(6.0, 0.42) : planar;
	float broad = grain(fibers * 3.1);
	float chisel = grain(fibers * 15.0 + broad * 1.9);
	float flecks = grain(planar * 47.0);
	float stain = grain(planar * 0.91);
	float wear = broad * 0.29 + chisel * 0.19 + flecks * 0.12;
	float damp = smoothstep(0.43, 0.77, stain * 0.79 + broad * 0.21);
	vec3 surface_color = base_color.rgb * (0.69 + wear);
	surface_color *= mix(vec3(1.0), vec3(0.77, 0.83, 0.94), damp * 0.52);
	float bump = (chisel * 0.0070 + broad * 0.003 + flecks * 0.0011);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 gx = cross(dy, NORMAL);
	vec3 gy = cross(NORMAL, dx);
	float scale = dot(dx, gx);
	vec3 uneven = (gx * dFdx(bump) + gy * dFdy(bump)) * sign(scale);
	NORMAL = normalize(NORMAL * max(abs(scale), 0.0000001) - uneven);
	ALBEDO = surface_color;
	ROUGHNESS = mix(finish_roughness, 0.24, damp * (surface_kind == 0 ? 0.78 : 0.37));
	SPECULAR = mix(0.34, 0.54, damp);
}
