extends Node3D

const BARK := preload("res://scripts/experiments/brod_exit/forest_bark.gdshader")
const CLEARING_TREE := Vector3(.50, 0.0, -38.0)

var _random := RandomNumberGenerator.new()
var _bark: Array[Dictionary] = []
var _crowns: Array[Dictionary] = []
var _bark_material := ShaderMaterial.new()


func _ready() -> void:
	_random.seed = 50342
	_tree(Vector3(-5.72, .02, -24.0), 6.9, .92, .92)
	_tree(Vector3(5.62, .02, -24.7), 6.1, .84, .62)
	_tree(Vector3(6.20, .04, -19.3), 5.2, 1.0, .46)
	_tree(Vector3(-6.62, .02, -20.6), 5.8, .91, .94)
	# Taller silhouettes on the banks frame the view through to the far path.
	_tree(Vector3(-8.04, .03, -27.1), 7.5, .76, .52)
	_tree(Vector3(-6.03, .04, -28.8), 6.05, .70, .44)
	_tree(Vector3(-10.23, .03, -28.9), 8.15, .16, .27)
	_tree(Vector3(7.84, .04, -26.6), 7.1, .67, .39)
	_tree(Vector3(10.03, .03, -24.9), 6.8, .74, .44)
	_tree(Vector3(6.75, .04, -29.8), 7.2, .58, .24)
	_tree(Vector3(12.50, .02, -29.2), 8.35, .15, .25)
	for row: int in 2:
		for column: int in 9:
			var x := (column - 4) * 2.45 + _random.randf_range(-.7, .7)
			if absf(x) < 1.8:
				continue
			var z := -31.7 - row * 4.5 + _random.randf_range(-1.3, .8)
			var corruption := .62 if row == 0 and column in [2, 6] else 0.0
			_tree(Vector3(x, 0, z), _random.randf_range(5.0, 9.0), corruption, .17)
	_tree(CLEARING_TREE, 5.85, .27, .29)

	var trunk := CylinderMesh.new()
	trunk.top_radius = .31
	trunk.bottom_radius = .50
	trunk.radial_segments = 8
	trunk.rings = 1
	trunk.height = 1.0
	_bark_material.shader = BARK
	_batch(trunk, _bark, _bark_material, true)

	var leaves := StandardMaterial3D.new()
	leaves.vertex_color_use_as_albedo = true
	leaves.roughness = .96
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	_batch(_crown_mesh(), _crowns, leaves, false)


func configure(values: Dictionary) -> void:
	var infected := bool(values["corruption"])
	_bark_material.set_shader_parameter("infection_amount",
		float(values["corruption_patches"]) * .01 if infected else 0.0)
	_bark_material.set_shader_parameter("infection_light", float(values["corruption_light"]) * .01)
	_bark_material.set_shader_parameter("infection_pulse", float(values["corruption_pulse"]) * .01)


func _tree(at: Vector3, height: float, infected: float, autumn: float) -> void:
	var lean := -signf(at.x) * height * .08
	var tip := at + Vector3(lean * 1.6, height, _random.randf_range(-.65, .34))
	var bend := at.lerp(tip, .48) + Vector3(-lean * .66, .04, _random.randf_range(-.27, .33))
	var bark := Color("#39272b").lerp(Color("#4b3430"), _random.randf() * .57)
	var seed := _random.randf()
	_limb(at, bend, height * .137, bark, infected, seed)
	_limb(bend, tip, height * .085, bark.darkened(.10), infected * .90, seed + .08)
	for j: int in 5:
		var azimuth := j * TAU / 5.0 + seed * TAU
		var axis := Vector3.RIGHT.rotated(Vector3.UP, azimuth)
		var fork := bend.lerp(tip, .055 + .162 * j)
		var end := fork + axis * height * _random.randf_range(.27, .39) + Vector3.UP * height * .19
		var elbow := fork.lerp(end, .57) + Vector3.DOWN * .21
		_limb(fork, elbow, height * .047, bark, infected * .76, seed + j * .073)
		_limb(elbow, end, height * .026, bark, infected * .42, seed + j * .073)
		var twig := end + axis.rotated(Vector3.UP, .78) * height * .16 + Vector3.UP * .44
		_limb(elbow.lerp(end, .47), twig, height * .018, bark, infected * .27, seed + j * .128)
		if j % 3 != 1:
			var foliage := Color("#19262b").lerp(Color("#73502c"), autumn * _random.randf_range(.50, 1.0))
			var span := height * _random.randf_range(.16, .22)
			var side := axis.cross(Vector3.UP)
			for cluster: int in 4:
				var spread := span * (float(cluster) - 1.5) * .28
				var at_crown := end + side * spread + axis * _random.randf_range(-.31, .45)
				at_crown.y += _random.randf_range(-.55, .46)
				var extent := Vector3(span, span * .61, span * .86) * _random.randf_range(.65, 1.12)
				_place_crown(at_crown, extent, azimuth + cluster * .72, foliage.darkened(cluster * .07))
			_place_crown(twig, Vector3(span, span * .59, span * .83) * .79, azimuth, foliage)
	for j: int in 3:
		var angle := TAU * j / 3.0 + seed * TAU
		var root_tip := at + Vector3(cos(angle), .025, sin(angle)) * height * .13
		_limb(at + Vector3.UP * .24, root_tip, height * .056, bark, infected * .74, seed + j * .07)


func _place_crown(at: Vector3, size: Vector3, yaw: float, tint: Color) -> void:
	_crowns.append({"transform": Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at), "color": tint})


func _limb(start: Vector3, end: Vector3, width: float, tint: Color, infected: float, seed: float) -> void:
	var up := start.direction_to(end)
	var tangent := up.cross(Vector3.BACK).normalized()
	var basis := Basis(tangent, up, tangent.cross(up)).scaled_local(Vector3(width, start.distance_to(end), width))
	_bark.append({"transform": Transform3D(basis, (start + end) * .5), "color": tint,
		"infection": Color(infected, fposmod(seed, 1.0), 0.0, 1.0)})


func _batch(mesh: Mesh, entries: Array[Dictionary], material: Material, casts_shadow: bool) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = material == _bark_material
	multimesh.mesh = mesh
	multimesh.instance_count = entries.size()
	for i: int in entries.size():
		var entry := entries[i]
		multimesh.set_instance_transform(i, entry["transform"])
		multimesh.set_instance_color(i, entry["color"])
		if multimesh.use_custom_data:
			multimesh.set_instance_custom_data(i, entry["infection"])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.layers = 3
	node.material_override = material
	if not casts_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _crown_mesh() -> ArrayMesh:
	# Several sprays of individual leaves give the trees a broken, airy silhouette.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random := RandomNumberGenerator.new()
	random.seed = 18745
	for i: int in 74:
		var azimuth := random.randf() * TAU
		var radius := sqrt(random.randf()) * .50
		var at := Vector3(cos(azimuth) * radius, random.randf_range(-.40, .40), sin(azimuth) * radius)
		var heading := Vector3(cos(azimuth + 1.0), random.randf_range(-.72, .57), sin(azimuth + 1.0)).normalized()
		var lateral := heading.cross(Vector3.UP).normalized().rotated(heading, random.randf_range(-.70, .70))
		var length := random.randf_range(.075, .159)
		var width := length * random.randf_range(.25, .48)
		var stem := at - heading * length * .53
		var tip := at + heading * length * .62
		var ridge := at + Vector3.UP * .014
		var tint := Color.WHITE.lerp(Color(.46, .38, .32), random.randf_range(.0, .61))
		for point: Vector3 in [stem, ridge, at + lateral * width, ridge, tip, at + lateral * width,
				stem, at - lateral * width, ridge, ridge, at - lateral * width, tip]:
			mesh.set_color(tint)
			mesh.add_vertex(point)
	mesh.generate_normals()
	return mesh.commit()
