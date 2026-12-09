extends RefCounted

const AREA := Rect2(-17.0, -25.0, 34.0, 39.0)
const SIZE := Vector2i(256, 256)


static func bake(shoals: Array[MultiMeshInstance3D]) -> ImageTexture:
	# Rasterize the existing rock caps once. Their height and tint can then be
	# sampled through the water without another camera or transparent depth pass.
	var bed := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_scatter_bottom(bed)
	for bank: MultiMeshInstance3D in shoals:
		var instances := bank.multimesh
		var sphere := instances.mesh as SphereMesh
		for i: int in instances.instance_count:
			var pose := bank.transform * instances.get_instance_transform(i)
			_stamp(bed, pose, Vector2(sphere.radius, sphere.height * .5), instances.get_instance_color(i))
	return ImageTexture.create_from_image(bed)


static func _scatter_bottom(bed: Image) -> void:
	# Silt pockets and eroded stones belong to the material height field.
	# Keep islands of clear water between the submerged deposits.
	var rng := RandomNumberGenerator.new()
	rng.seed = 783941
	for patch: int in 31:
		var side := -1.0 if patch % 2 == 0 else 1.0
		var center := Vector2(side * rng.randf_range(3.2, 11.0), rng.randf_range(-10.8, 10.1))
		if patch < 10:
			center = Vector2(rng.randf_range(-7.3, 7.3), rng.randf_range(.45, 9.9))
		var ledge := rng.randf_range(-.65, -.37)
		var neighbors := PackedVector3Array()
		for index: int in rng.randi_range(12, 21):
			var point := center + Vector2(rng.randfn(0.0, 1.19), rng.randfn(0.0, .80))
			var width := rng.randf_range(.15, .55)
			if not _clear_pocket(point, width, neighbors):
				continue
			neighbors.append(Vector3(point.x, point.y, width))
			var height := width * rng.randf_range(.29, .57)
			var turn := Basis(Vector3.UP, rng.randf_range(-PI, PI))
			turn = turn.scaled_local(Vector3(1.0, 1.0, rng.randf_range(.69, 1.43)))
			var pose := Transform3D(turn, Vector3(point.x, ledge - height * .36, point.y))
			var gray := rng.randf_range(.22, .58)
			_stamp(bed, pose, Vector2(width, height), Color(gray * .86, gray, gray * 1.07))


static func _clear_pocket(point: Vector2, width: float, neighbors: PackedVector3Array) -> bool:
	for stone: Vector3 in neighbors:
		if point.distance_to(Vector2(stone.x, stone.y)) < (width + stone.z) * .81:
			return false
	return true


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
