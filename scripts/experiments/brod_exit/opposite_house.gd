extends Node3D

const CORRUPTION := preload("res://scripts/experiments/brod_exit/corruption.gdshader")
const HOUSE_BOUNDS := AABB(Vector3(-11.40, -.03, -19.43), Vector3(7.17, 7.0, 7.85))
const HOUSE_MATERIALS := [&"tile_2", &"tile_101", &"tile_4", &"tile_6", &"tile_13", &"tile_99"]
const WALL_MIRROR := Vector3(-1, 1, 1)
const SETBACK := Vector3(2.03, 0, 0)
const FACADE_PATCH := Vector3(6.68, 1.32, -17.90)

var _infection: MeshInstance3D


func build(source: Mesh) -> void:
	# The village import batches geometry by texture. Take the nearest house's
	# triangles and original materials, excluding lanterns and street props.
	var house := ArrayMesh.new()
	for surface: int in source.get_surface_count():
		var material := source.surface_get_material(surface)
		if material.resource_name not in HOUSE_MATERIALS:
			continue
		var data := source.surface_get_arrays(surface)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
		var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(material)
		var count := indices.size() if not indices.is_empty() else points.size()
		var kept := false
		for i: int in range(0, count, 3):
			var a := indices[i] if not indices.is_empty() else i
			var b := indices[i + 1] if not indices.is_empty() else i + 1
			var c := indices[i + 2] if not indices.is_empty() else i + 2
			if not (HOUSE_BOUNDS.has_point(points[a]) and HOUSE_BOUNDS.has_point(points[b]) and HOUSE_BOUNDS.has_point(points[c])):
				continue
			for index: int in [a, c, b]:
				tool.set_normal(normals[index] * WALL_MIRROR)
				tool.set_color(colors[index])
				tool.set_uv(uvs[index])
				tool.add_vertex(points[index] * WALL_MIRROR + SETBACK)
			kept = true
		if kept:
			tool.index()
			tool.commit(house)
	var visual := MeshInstance3D.new()
	visual.mesh = house
	visual.layers = 3
	add_child(visual)
	_build_infection()


func _build_infection() -> void:
	var extent := Vector3(.07, 1.11, .65)
	var quad := QuadMesh.new()
	quad.size = Vector2(extent.z, extent.y) * 2.0
	quad.orientation = PlaneMesh.FACE_X
	_infection = MeshInstance3D.new()
	_infection.position = FACADE_PATCH
	_infection.rotation.y = PI
	_infection.mesh = quad
	_infection.layers = 3
	_infection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = CORRUPTION
	material.set_shader_parameter("center", Vector3.ZERO)
	material.set_shader_parameter("extent", extent)
	material.set_shader_parameter("seed", 3.71)
	_infection.material_override = material
	add_child(_infection)


func configure_infection(values: Dictionary) -> void:
	_infection.visible = bool(values["corruption"]) and float(values["corruption_patches"]) > 0
	var material := _infection.material_override as ShaderMaterial
	material.set_shader_parameter("emissive", float(values["corruption_light"]) * .008)
	material.set_shader_parameter("pulse", float(values["corruption_pulse"]) * .01)
	material.set_shader_parameter("specks", float(values["corruption_spores"]) * .01)
