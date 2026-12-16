extends RefCounted

const VILLAGE := preload("res://assets/exploration/brod_walk_v12/village.glb")
const LOTS := [
	AABB(Vector3(-12.15, -.02, 9.40), Vector3(8.45, 7.3, 7.85)),
	AABB(Vector3(-11.50, -.02, .38), Vector3(7.21, 7.1, 6.63)),
	AABB(Vector3(-12.00, -.02, -19.15), Vector3(7.66, 7.3, 7.1)),
]
const TAVERN := AABB(Vector3(-12.2, -.02, -9.1), Vector3(8.7, 7.3, 7.1))
const ENTRANCE_FENCE := AABB(Vector3(6.23, -.05, 11.35), Vector3(.94, 1.8, 3.03))
const ENTRANCE_VERGE := AABB(Vector3(4.1, -.02, 11.76), Vector3(10, 2.4, 3.88))

static var _houses: Array[ArrayMesh] = []


static func houses() -> Array[ArrayMesh]:
	if not _houses.is_empty():
		return _houses
	var village := VILLAGE.instantiate()
	var source := (village.get_node("Buildings") as MeshInstance3D).mesh as ArrayMesh
	for lot: AABB in LOTS:
		var center := lot.get_center()
		_houses.append(_extract(source, lot, Vector3(center.x, 0, center.z), true))
	village.free()
	return _houses


static func open_entrance(source: ArrayMesh) -> ArrayMesh:
	# Open just the old riverside fence where it crosses the new approach.
	return _extract(source, ENTRANCE_FENCE, Vector3.ZERO, false)


static func tavern() -> ArrayMesh:
	var village := VILLAGE.instantiate()
	var center := TAVERN.get_center()
	var source := (village.get_node("Buildings") as MeshInstance3D).mesh as ArrayMesh
	var result := _extract(source, TAVERN, Vector3(center.x, 0, center.z), true)
	village.free()
	return result


static func street_materials(surfaces: Array[int]) -> Array[StandardMaterial3D]:
	var village := VILLAGE.instantiate()
	var street := (village.get_node("Street") as MeshInstance3D).mesh
	var materials: Array[StandardMaterial3D] = []
	for surface in surfaces:
		var material := street.surface_get_material(surface) as StandardMaterial3D
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		materials.append(material)
	village.free()
	return materials


static func _extract(source: ArrayMesh, region: AABB, origin: Vector3, keep: bool) -> ArrayMesh:
	var result := ArrayMesh.new()
	for i in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(i)
		var src: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		var vertex_count := src.size() if indices.is_empty() else indices.size()
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added := false
		for j in range(0, vertex_count - 2, 3):
			var a := j if indices.is_empty() else indices[j]
			var b := j + 1 if indices.is_empty() else indices[j + 1]
			var c := j + 2 if indices.is_empty() else indices[j + 2]
			var center := (src[a] + src[b] + src[c]) / 3.0
			if not keep and i >= 16 and ENTRANCE_VERGE.has_point(center):
				continue
			if region.has_point(center) != keep:
				continue
			added = true
			for vertex: int in [a, b, c]:
				surface.set_normal(normal[vertex])
				surface.set_color(colors[vertex])
				surface.set_uv(uv[vertex])
				surface.add_vertex(src[vertex] - origin)
		if added:
			var material := source.surface_get_material(i) as StandardMaterial3D
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			material.vertex_color_is_srgb = true
			surface.set_material(material)
			surface.commit(result)
	return result
