extends Node3D

const SURFACE := preload("res://scripts/exploration_3d/brod_3d_surface.gdshader")
const MIST := preload("res://scripts/exploration_3d/brod_3d_mist.gdshader")
const WET_GROUND := ["soil", "wet", "cobbles", "cobbles b", "cobbles c"]
const MASONRY := ["stone", "stone b", "stone c", "grout", "plaster", "roof", "roof b", "roof c"]
const TIMBER := ["wood", "wood b", "wood c", "eave"]
const MIST_PATCHES := [
	[Vector3(-6.3, 0.63, 8.4), Vector2(10.0, 12.0)],
	[Vector3(-3.8, 0.48, 1.0), Vector2(6.0, 4.1)],
	[Vector3(-6.7, 1.08, -5.7), Vector2(10.5, 13.5)],
	[Vector3(7.5, 0.92, -5.6), Vector2(10.4, 13.8)],
	[Vector3(-2.6, 0.67, -8.0), Vector2(9.8, 5.6)],
	[Vector3(1.8, 1.20, -19.2), Vector2(16.0, 9.4)],
]


func _ready() -> void:
	for child: Node in get_children():
		if child is MeshInstance3D:
			_detail_surfaces(child)
	var haze := ShaderMaterial.new()
	haze.shader = MIST
	for patch: Array in MIST_PATCHES:
		var plane := PlaneMesh.new()
		plane.size = patch[1]
		var wisp := MeshInstance3D.new()
		wisp.mesh = plane
		wisp.material_override = haze
		wisp.position = patch[0]
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wisp)


func _detail_surfaces(part: MeshInstance3D) -> void:
	for index: int in range(part.mesh.get_surface_count()):
		var original := part.mesh.surface_get_material(index) as StandardMaterial3D
		if original == null:
			continue
		var name_key := original.resource_name.to_lower()
		var kind := 0
		var roughness := 0.55
		if name_key in MASONRY:
			kind = 1
			roughness = 0.77
		elif name_key in TIMBER:
			kind = 2
			roughness = 0.79
		elif name_key == "wet":
			roughness = 0.16
		elif name_key not in WET_GROUND:
			continue
		var surface := ShaderMaterial.new()
		surface.shader = SURFACE
		surface.set_shader_parameter("base_color", original.albedo_color)
		surface.set_shader_parameter("surface_kind", kind)
		surface.set_shader_parameter("finish_roughness", roughness)
		part.set_surface_override_material(index, surface)
