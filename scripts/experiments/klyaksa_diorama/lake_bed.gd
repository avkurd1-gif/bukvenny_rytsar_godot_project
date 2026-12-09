extends RefCounted

const AREA := Rect2(-17.0, -25.0, 34.0, 39.0)
const SIZE := Vector2i(256, 256)


static func bake(shoals: Array[MultiMeshInstance3D]) -> ImageTexture:
	# Rasterize the existing rock caps once. Their height and tint can then be
	# sampled through the water without another camera or transparent depth pass.
	var bed := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	for bank: MultiMeshInstance3D in shoals:
		var instances := bank.multimesh
		var sphere := instances.mesh as SphereMesh
		for i: int in instances.instance_count:
			var pose := bank.transform * instances.get_instance_transform(i)
			_stamp(bed, pose, Vector2(sphere.radius, sphere.height * .5), instances.get_instance_color(i))
	return ImageTexture.create_from_image(bed)


static func _stamp(bed: Image, pose: Transform3D, radius: Vector2, stone: Color) -> void:
	var center := Vector2(pose.origin.x, pose.origin.z)
	var u := Vector2(pose.basis.x.x, pose.basis.x.z) * radius.x
	var v := Vector2(pose.basis.z.x, pose.basis.z.z) * radius.x
	var half_height := absf(pose.basis.y.y) * radius.y
	var extent := u.abs() + v.abs()
	var pixels_per_meter := Vector2(SIZE) / AREA.size
	var lower := Vector2i(((center - extent - AREA.position) * pixels_per_meter).floor()).max(Vector2i.ZERO)
	var upper := Vector2i(((center + extent - AREA.position) * pixels_per_meter).ceil()).min(SIZE - Vector2i.ONE)
	var normalizer := u.cross(v)
	if absf(normalizer) < .001:
		return
	var tint := stone.get_luminance()
	for y: int in range(lower.y, upper.y + 1):
		for x: int in range(lower.x, upper.x + 1):
			var at := (Vector2(x, y) + Vector2(.5, .5)) / pixels_per_meter + AREA.position - center
			var local := Vector2(at.cross(v), u.cross(at)) / normalizer
			var cap := 1.0 - local.length_squared()
			if cap <= 0.0:
				continue
			var height := pose.origin.y + sqrt(cap) * half_height
			var encoded := clampf((height + 1.0) * .8, .01, 1.0)
			if encoded > bed.get_pixel(x, y).r:
				bed.set_pixel(x, y, Color(encoded, tint, smoothstep(.0, .35, cap), 1.0))
