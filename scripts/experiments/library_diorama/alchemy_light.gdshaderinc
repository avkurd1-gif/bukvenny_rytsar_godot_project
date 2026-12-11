const vec3 LAB_TORCH_LEFT = vec3(-8.06, 2.49, 1.22);
const vec3 LAB_TORCH_RIGHT = vec3(8.06, 2.49, 1.22);
const vec3 LAB_TORCH_REAR_LEFT = vec3(-4.45, 2.67, -8.67);
const vec3 LAB_TORCH_REAR_RIGHT = vec3(4.45, 2.67, -8.67);
const vec3 LAB_TANK = vec3(-6.51, 1.04, -5.92);
const vec3 LAB_RETORT = vec3(8.20, 1.62, -3.58);

float lab_pool(vec3 point, vec3 lamp, float reach, vec3 normal_world) {
	vec3 delta = lamp - point;
	float distance_factor = 1.0 - smoothstep(.16, 1.0, length(delta) / reach);
	float incidence = max(dot(normalize(delta), normal_world), 0.0);
	return distance_factor * distance_factor * (.19 + .81 * incidence);
}

vec3 lab_light(vec3 point, vec3 normal_world) {
	float torch = lab_pool(point, LAB_TORCH_LEFT, 6.35, normal_world);
	torch += lab_pool(point, LAB_TORCH_RIGHT, 6.35, normal_world);
	torch += .77 * lab_pool(point, LAB_TORCH_REAR_LEFT, 5.65, normal_world);
	torch += .77 * lab_pool(point, LAB_TORCH_REAR_RIGHT, 5.65, normal_world);
	float glass = 1.22 * lab_pool(point, LAB_TANK, 6.1, normal_world);
	glass += .62 * lab_pool(point, LAB_RETORT, 4.65, normal_world);
	return vec3(.67, .078, .97) * torch + vec3(.92, .076, 1.0) * glass;
}

float lab_specular(vec3 point, vec3 lamp, float reach, vec3 normal_world, vec3 view, float rough_lobe) {
	vec3 delta = lamp - point;
	float distance_squared = dot(delta, delta);
	if (distance_squared >= reach * reach) {
		return 0.0;
	}
	vec3 toward = delta * inversesqrt(max(distance_squared, .0001));
	float facing = max(dot(normal_world, toward), 0.0);
	vec3 half_vector = normalize(toward + view);
	float incidence = max(dot(normal_world, half_vector), 0.0);
	float falloff = 1.0 - distance_squared / (reach * reach);
	return pow(incidence, rough_lobe) * falloff * falloff * facing;
}

vec3 lab_stone_sheen(vec3 point, vec3 normal_world, vec3 view, float rough_lobe) {
	float near_torches = lab_specular(point, LAB_TORCH_LEFT, 8.0, normal_world, view, rough_lobe);
	near_torches += lab_specular(point, LAB_TORCH_RIGHT, 8.0, normal_world, view, rough_lobe);
	float far_torches = lab_specular(point, LAB_TORCH_REAR_LEFT, 8.3, normal_world, view, rough_lobe);
	far_torches += lab_specular(point, LAB_TORCH_REAR_RIGHT, 8.3, normal_world, view, rough_lobe);
	float glass = lab_specular(point, LAB_TANK, 6.7, normal_world, view, rough_lobe);
	glass += .78 * lab_specular(point, LAB_RETORT, 6.7, normal_world, view, rough_lobe);
	return vec3(.58,.13,1.0) * near_torches + vec3(.82,.24,1.0) * far_torches +
		vec3(1.0,.22,.90) * glass;
}

float lab_floor_bounce(vec2 point, vec2 lamp, float length_scale) {
	vec2 inward = vec2(-sign(lamp.x), 0.0);
	vec2 offset = point - lamp - inward * 1.68 - vec2(0.0, 2.12);
	vec2 ellipse = vec2(offset.x + sign(lamp.x) * offset.y * .24, offset.y) * vec2(.93, length_scale);
	return exp2(-dot(ellipse, ellipse) * 2.12);
}

vec3 lab_floor_patina(vec2 point) {
	float torch = lab_floor_bounce(point, LAB_TORCH_LEFT.xz, .32);
	torch += lab_floor_bounce(point, LAB_TORCH_RIGHT.xz, .32);
	float rear = lab_floor_bounce(point, LAB_TORCH_REAR_LEFT.xz, .27);
	rear += lab_floor_bounce(point, LAB_TORCH_REAR_RIGHT.xz, .27);
	float glass = lab_floor_bounce(point, LAB_TANK.xz, .36);
	glass += .65 * lab_floor_bounce(point, LAB_RETORT.xz, .42);
	return vec3(.54,.16,.98) * torch + vec3(.54,.15,.80) * rear * .54 +
		vec3(.94,.15,.71) * glass * .80;
}
