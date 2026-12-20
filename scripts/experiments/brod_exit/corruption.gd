extends Node3D
## Surface patches use copies of the original triangles, clipped in the shader.

const FINISH := preload("res://scripts/experiments/brod_exit/corruption.gdshader")
# The first patches sit on the lodge's street-facing stonework. The smaller
# traces catch the timber of the right-hand outbuilding and the lane wall.
const SITES := [
	Vector3(-4.682, 1.20, -17.94), Vector3(-4.682, 2.32, -15.74),
	Vector3(5.091, 1.82, -13.78), Vector3(-4.682, 2.15, -17.34),
	Vector3(5.58, .69, -25.665),
]
const SIZE := [
	Vector3(.29, 1.12, .68), Vector3(.25, .92, .63),
	Vector3(.26, .71, .58), Vector3(.24, .71, .50),
	Vector3(.47, .45, .19),
]

var patch_count := 0
var world_centers := PackedVector3Array()
var _patches: Array[MeshInstance3D] = []

func build(buildings: MeshInstance3D) -> void:
	var faces := buildings.mesh.get_faces()
	world_centers.resize(SITES.size())
	for i: int in SITES.size():
		var extent: Vector3 = SIZE[i]
		var at: Vector3 = SITES[i]
		var area := AABB(at - extent, extent * 2.0)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for index: int in range(0, faces.size(), 3):
			var a := buildings.transform * faces[index]
			var b := buildings.transform * faces[index + 1]
			var c := buildings.transform * faces[index + 2]
			var bounds := AABB(a, Vector3.ZERO).expand(b).expand(c)
			if not area.intersects(bounds):
				continue
			var normal := (c - a).cross(b - a).normalized()
			for point: Vector3 in [a, b, c]:
				surface.set_normal(normal)
				surface.add_vertex(point + normal * .009)
		var patch_mesh := surface.commit()
		if patch_mesh == null:
			continue
		world_centers[_patches.size()] = to_global(at)
		var patch := MeshInstance3D.new()
		patch.mesh = patch_mesh
		patch.layers = buildings.layers
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = FINISH
		material.set_shader_parameter("center", at)
		material.set_shader_parameter("extent", extent)
		material.set_shader_parameter("seed", float(i) * 2.79)
		patch.material_override = material
		add_child(patch)
		_patches.append(patch)


func configure(values: Dictionary) -> void:
	patch_count = clampi(roundi(_patches.size() * float(values["corruption_patches"]) * .01), 0, _patches.size())
	visible = bool(values["corruption"])
	for i: int in _patches.size():
		var patch := _patches[i]
		patch.visible = i < patch_count
		var material := patch.material_override as ShaderMaterial
		material.set_shader_parameter("emissive", values["corruption_light"] * .01)
		material.set_shader_parameter("pulse", values["corruption_pulse"] * .01)
		material.set_shader_parameter("specks", values["corruption_spores"] * .01)
