extends Node3D

const STONE := preload("res://scripts/experiments/klyaksa_diorama/shore_stone.gdshader")
const GREEN := [Color("#35463e"), Color("#53614c"), Color("#484f49"), Color("#797152")]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 93381
	_make_stones(rng)
	_make_reeds(rng)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("#302b38")
	bark.roughness = .96
	_tree(Vector3(-12.4, -.55, 5.5), Vector3(-.8, 5.6, -.15), bark, false)
	_tree(Vector3(12.8, -.52, 6.5), Vector3(.3, 5.2, -.25), bark, true)
	_tree(Vector3(-16.5, -.45, -7.8), Vector3(1.4, 6.5, .30), bark, false)
	_tree(Vector3(15.1, -.5, -10.3), Vector3(-.85, 6.6, -.3), bark, true)


func _make_stones(rng: RandomNumberGenerator) -> void:
	var rock := SphereMesh.new()
	rock.radius = .64
	rock.height = 1.14
	rock.radial_segments = 8
	rock.rings = 3
	var stone := ShaderMaterial.new()
	stone.shader = STONE
	rock.material = stone
	var landscape := MultiMeshInstance3D.new()
	landscape.name = "WetShore"
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = rock
	instances.instance_count = 136
	landscape.multimesh = instances
	add_child(landscape)
	for index: int in instances.instance_count:
		var edge := -1.0 if index % 2 == 0 else 1.0
		var center: Vector3
		var dimensions: Vector3
		if index < 77:
			center = Vector3(edge * rng.randf_range(9.9, 13.8), -.06, rng.randf_range(-15.0, 11.0))
			dimensions = Vector3(rng.randf_range(.45, 2.6), rng.randf_range(.32, 1.4), rng.randf_range(.5, 2.4))
		elif index < 111:
			center = Vector3(rng.randf_range(-13.0, 13.0), -.04, rng.randf_range(4.4, 11.6))
			dimensions = Vector3(rng.randf_range(.47, 1.68), rng.randf_range(.19, .48), rng.randf_range(.6, 1.5))
		else:
			center = Vector3(rng.randf_range(-23.0, 23.0), -.21, rng.randf_range(-23.1, -17.5))
			dimensions = Vector3(rng.randf_range(.4, 3.0), rng.randf_range(.35, .95), rng.randf_range(.6, 2.3))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-.07, .07), rng.randf_range(0, TAU), .09))
		instances.set_instance_transform(index, Transform3D(turn.scaled_local(dimensions), center))
		var tint := Color("#657187").lerp(Color("#50424d"), rng.randf() * .82)
		instances.set_instance_color(index, tint)


func _make_reeds(rng: RandomNumberGenerator) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tuft: int in 84:
		var edge := -1.0 if tuft % 2 == 0 else 1.0
		var x := rng.randf_range(10.1, 13.5) * edge
		var z := rng.randf_range(-18.0, 8.0)
		if tuft > 64:
			x = rng.randf_range(-12.0, 12.0)
			z = rng.randf_range(5.5, 10.2)
		for blade: int in rng.randi_range(5, 10):
			var root := Vector3(x + rng.randf_range(-.43, .43), -.10, z + rng.randf_range(-.36, .36))
			var angle := rng.randf_range(0.0, TAU)
			var cross := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(.025, .056)
			var tip := root + Vector3(rng.randf_range(-.25, .25), rng.randf_range(.43, 1.26), rng.randf_range(-.22, .22))
			var color: Color = GREEN[rng.randi_range(0, GREEN.size() - 1)]
			surface.set_color(Color("#202b30"))
			surface.add_vertex(root - cross)
			surface.add_vertex(root + cross)
			surface.set_color(color)
			surface.add_vertex(tip)
	surface.generate_normals()
	var reeds := MeshInstance3D.new()
	reeds.name = "Reeds"
	reeds.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .89
	reeds.material_override = material
	add_child(reeds)


func _tree(root: Vector3, stem: Vector3, bark: StandardMaterial3D, flip: bool) -> void:
	var bend := root + stem * .44
	var crown := root + stem
	_limb(root, bend, .63, .39, bark)
	_limb(bend, crown, .39, .13, bark)
	var toward := -1.0 if flip else 1.0
	var arch := bend + Vector3(toward * 2.35, 1.36, -0.45)
	_limb(bend, arch, .28, .15, bark)
	_limb(arch, arch + Vector3(toward * 2.33, 1.03, -.35), .15, .012, bark)
	_limb(arch, arch + Vector3(toward * 1.0, 1.39, -.06), .11, .018, bark)
	_limb(crown - stem * .20, crown + Vector3(toward * 2.19, .74, -.40), .17, .022, bark)
	_limb(crown, crown + Vector3(toward * .54, 1.68, -.29), .13, .018, bark)


func _limb(from: Vector3, to: Vector3, root: float, tip: float, material: StandardMaterial3D) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.height = from.distance_to(to)
	cylinder.bottom_radius = root
	cylinder.top_radius = tip
	cylinder.radial_segments = 7
	cylinder.rings = 1
	var limb := MeshInstance3D.new()
	limb.mesh = cylinder
	limb.material_override = material
	limb.transform = Transform3D(Basis(Quaternion(Vector3.UP, from.direction_to(to))), (from + to) * .5)
	add_child(limb)
