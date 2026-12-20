extends RefCounted


static func apply(camera: Camera3D, settings: Dictionary, anchor: Vector3, playfield: PackedVector3Array) -> float:
	var pitch := deg_to_rad(settings["pitch"])
	var yaw := deg_to_rad(settings["yaw"])
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.look_at_from_position(anchor + offset * float(settings["distance"]), anchor)
	var aperture := tan(deg_to_rad(settings["fov"] * .5))
	var aspect := camera.get_viewport().get_visible_rect().size.aspect()
	for feet: Vector3 in playfield:
		var edge := camera.to_local(feet)
		var limit := absf(edge.x) + .54
		aperture = maxf(aperture, limit / (-edge.z * aspect * .985))
		aperture = maxf(aperture, absf(edge.y) / (-edge.z * .88))
	camera.fov = rad_to_deg(2.0 * atan(aperture))
	return camera.fov


static func focus_on_field(focus: ShaderMaterial, camera: Camera3D, corners: PackedVector3Array,
		center: Vector3, tilt: float, actor_height: float) -> void:
	var far := 0.0
	var near := 0.0
	var toward_eye := camera.global_position - center
	toward_eye.y = 0.0
	toward_eye = toward_eye.normalized()
	var slope := tan(tilt)
	for corner: Vector3 in corners:
		var offset := corner - center
		for height: float in [0.0, actor_height]:
			var plane := offset.dot(toward_eye) + (offset.y + height) * slope
			far = minf(far, plane)
			near = maxf(near, plane)
	focus.set_shader_parameter("focus_center", center)
	focus.set_shader_parameter("field_planes", Vector2(far, near))
