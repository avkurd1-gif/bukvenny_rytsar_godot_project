extends RefCounted

# Offsets in world X from the exit towards the village entrance.
const STREET := [
	Vector2(-24.5, 0.0), Vector2(-5.3, 0.0), Vector2(.5, -4.1),
	Vector2(6.7, 3.35), Vector2(13.7, 0.0), Vector2(19.5, 0.0),
]


static func shift(z: float) -> float:
	for i in range(1, STREET.size()):
		var end: Vector2 = STREET[i]
		if z <= end.x:
			var start: Vector2 = STREET[i - 1]
			var t := smoothstep(start.x, end.x, z)
			return lerpf(start.y, end.y, t)
	return 0.0


static func position_on_street(point: Vector3) -> Vector3:
	return Vector3(point.x + shift(point.z), point.y, point.z)


static func bend_mesh(source: Mesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for i in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index in range(vertices.size()):
			var vertex := vertices[index]
			var slope := (shift(vertex.z + .01) - shift(vertex.z - .01)) / .02
			vertices[index] = position_on_street(vertex)
			if not normals.is_empty():
				var normal := normals[index]
				normal.z -= slope * normal.x
				normals[index] = normal.normalized()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		if not normals.is_empty():
			arrays[Mesh.ARRAY_NORMAL] = normals
		result.add_surface_from_arrays(source.surface_get_primitive_type(i), arrays)
		result.surface_set_material(i, source.surface_get_material(i))
	return result
