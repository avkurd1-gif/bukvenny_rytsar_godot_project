extends RefCounted

const PITCH := 27.0
const YAW := 90.0
const DISTANCE := 31.0
const FOV := 19.0


static func follow(camera: Camera3D, target: Vector3, distance := DISTANCE) -> void:
	var pitch := deg_to_rad(PITCH)
	var offset := Vector3(cos(pitch), sin(pitch), 0.0) * distance
	camera.look_at_from_position(target + offset, target)


static func fitted_fov(aspect: float, base := FOV) -> float:
	return maxf(base, rad_to_deg(2.0 * atan(tan(deg_to_rad(base * .5)) * .62 / maxf(aspect, .01))))
