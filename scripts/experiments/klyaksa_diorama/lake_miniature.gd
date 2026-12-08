extends Node3D
## Visual dressing for the second lake experiment. The original arena owns gameplay.

const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const Framing := preload("res://scripts/experiments/arena_framing.gd")
const OPTICS := preload("res://scripts/experiments/diorama/tilt_shift.gdshader")
const GRADE := preload("res://scripts/experiments/diorama/diorama_grade.gdshader")
const STONE := preload("res://scripts/experiments/klyaksa_diorama/shore_stone.gdshader")
const LANTERN_POINTS := [Vector3(-6.9, .92, -12.4), Vector3(6.35, .78, -17.3)]
const SAGE := [Color("#324642"), Color("#58624b"), Color("#77735c"), Color("#9a7954")]

var _focus: ShaderMaterial
var _grade: ShaderMaterial
var _water: ShaderMaterial
var _environment: Environment
var _moon: DirectionalLight3D
var _lamps: Array[OmniLight3D] = []
var _glass := StandardMaterial3D.new()


func build(lake: Node3D, focus: ShaderMaterial, grade: ShaderMaterial, water: ShaderMaterial) -> void:
	_focus = focus
	_grade = grade
	_water = water
	_focus.shader = OPTICS
	_grade.shader = GRADE
	_water.set_shader_parameter("miniature", true)
	_water.set_shader_parameter("shore_light", LANTERN_POINTS[0])
	_water.set_shader_parameter("far_light", LANTERN_POINTS[1])
	var world := lake.get_node("Light") as WorldEnvironment
	world.environment = world.environment.duplicate()
	_environment = world.environment
	_environment.background_color = Color("#192439")
	_environment.ambient_light_color = Color("#817f9a")
	_moon = lake.get_node("Moon")
	_moon.light_color = Color("#bbc9eb")
	_moon.rotation_degrees = Vector3(-38, -26, 0)
	_moon.directional_shadow_max_distance = 36.0
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.albedo_color = Color("#ffc279")
	_glass.emission_enabled = true
	_glass.emission = Color("#ff994e")

	var rng := RandomNumberGenerator.new()
	rng.seed = 925041
	_add_banks(rng)
	_add_reed_beds(rng)
	for point: Vector3 in LANTERN_POINTS:
		_add_lantern(point)

	# Reuse the lake's irregular tree geometry for the distant silhouette.
	var shore = lake.get_node("Shore")
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("#28303a")
	bark.roughness = .93
	shore._tree(Vector3(-10.8, -.35, -13.1), Vector3(.35, 4.1, -.28), bark, false)
	shore._tree(Vector3(9.4, -.35, -14.9), Vector3(-.84, 5.3, -.36), bark, true)
	shore._tree(Vector3(-5.4, -.38, -22.4), Vector3(-.40, 4.3, .18), bark, true)
	shore._tree(Vector3(5.1, -.36, -22.2), Vector3(.43, 4.9, .12), bark, false)


func apply(settings: Dictionary, camera: Camera3D, field: PackedVector3Array) -> void:
	Profile.apply_optics(_focus, _grade, settings)
	var warm := float(settings["warm"]) * .01
	var cold := float(settings["cold"]) * .01
	var shadows := int(settings["shadows"])
	_moon.light_energy = cold * .92
	_moon.shadow_enabled = shadows > 0
	_moon.shadow_blur = 1.7 if shadows == 1 else .9
	_environment.ambient_light_energy = .31 + cold * .36
	_glass.emission_energy_multiplier = warm * 1.30
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = warm * 1.62
	_focus.set_shader_parameter("lantern_position", LANTERN_POINTS[0])
	_focus.set_shader_parameter("lantern_strength", warm * .68)
	_water.set_shader_parameter("cold_light", cold)
	_water.set_shader_parameter("warm_light", warm)
	_water.set_shader_parameter("reflection_strength", settings["reflections"] * .01)
	Framing.focus_on_field(_focus, camera, field, Vector3(0, .90, -1.32),
		deg_to_rad(settings["focus_tilt"]), 4.30)


func _add_banks(rng: RandomNumberGenerator) -> void:
	var material := ShaderMaterial.new()
	material.shader = STONE
	var stone := SphereMesh.new()
	stone.radius = .58
	stone.height = 1.08
	stone.radial_segments = 8
	stone.rings = 4
	stone.material = material
	var bank := MultiMesh.new()
	bank.transform_format = MultiMesh.TRANSFORM_3D
	bank.use_colors = true
	bank.mesh = stone
	bank.instance_count = 122
	for i: int in bank.instance_count:
		var side := 1.0 if i % 2 == 0 else -1.0
		var point := Vector3(side * rng.randf_range(4.5, 10.4), rng.randf_range(-.21, .22),
			rng.randf_range(6.7, 11.6))
		if i >= 48:
			point = Vector3(rng.randf_range(-14.6, 14.6), rng.randf_range(-.32, .03),
				rng.randf_range(-22.8, -14.0))
		var size := rng.randf_range(.33, 1.20)
		if i < 10:
			size *= 2.0
		var stretch := Vector3(size * 1.40, size * rng.randf_range(.48, .72), size * 1.17)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-.2, .2), rng.randf() * TAU, .07))
		bank.set_instance_transform(i, Transform3D(turn.scaled_local(stretch), point))
		var tint := Color("#3d4658").lerp(Color("#6d6a64"), rng.randf() * .76)
		bank.set_instance_color(i, tint)
	var mesh := MultiMeshInstance3D.new()
	mesh.multimesh = bank
	add_child(mesh)


func _add_reed_beds(rng: RandomNumberGenerator) -> void:
	var reeds := SurfaceTool.new()
	reeds.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cluster: int in 75:
		var side := -1.0 if cluster % 2 == 0 else 1.0
		var center := Vector3(side * rng.randf_range(4.4, 10.1), -.07, rng.randf_range(6.3, 10.8))
		var reach := rng.randf_range(.46, 1.55)
		if cluster > 42:
			center = Vector3(rng.randf_range(-12.2, 12.2), -.16, rng.randf_range(-20.0, -14.1))
			reach *= .66
		for i: int in 7:
			var root := center + Vector3(rng.randf_range(-.29, .29), 0, rng.randf_range(-.24, .24))
			var angle := rng.randf() * TAU
			var right := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(.032, .077)
			var curl := Vector3(rng.randf_range(-.34, .34), reach * rng.randf_range(.64, 1.22),
				rng.randf_range(-.30, .30))
			var mid := root + curl * .56 - Vector3.RIGHT * .10
			var tint: Color = SAGE[rng.randi_range(0, SAGE.size() - 1)]
			var points := [
				root - right, mid + right * .62, root + right,
				root - right, mid - right * .62, mid + right * .62,
				mid - right * .62, root + curl, mid + right * .62
			]
			for vertex: Vector3 in points:
				reeds.set_color(tint.darkened(.44) if vertex.y < .10 else tint)
				reeds.add_vertex(vertex)
	reeds.generate_normals()
	var material := StandardMaterial3D.new()
	material.roughness = .89
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := MeshInstance3D.new()
	mesh.mesh = reeds.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _add_lantern(point: Vector3) -> void:
	var iron := StandardMaterial3D.new()
	iron.roughness = .76
	iron.albedo_color = Color("#302a31")
	_box(Vector3(point.x, point.y * .37 - .15, point.z),
		Vector3(.10, point.y * .75, .10), iron)
	_box(point + Vector3.UP * .12, Vector3(.28, .065, .27), iron)
	_box(point - Vector3.UP * .11, Vector3(.24, .059, .24), iron)
	_box(point, Vector3(.16, .21, .16), _glass)
	for x: float in [-.088, .088]:
		for z: float in [-.088, .088]:
			_box(point + Vector3(x, 0, z), Vector3(.018, .22, .018), iron)
	var light := OmniLight3D.new()
	light.position = point + Vector3(0, .16, .22)
	light.light_color = Color("#efaa68")
	light.omni_range = 5.3
	light.omni_attenuation = 1.7
	add_child(light)
	_lamps.append(light)


func _box(position_in_world: Vector3, extent: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = position_in_world
	add_child(node)
