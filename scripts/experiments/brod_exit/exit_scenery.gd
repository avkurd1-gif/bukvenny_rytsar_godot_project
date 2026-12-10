extends Node3D

const Walk := preload("res://scripts/exploration_walk/brod_walk.gd")
const STONE := preload("res://scripts/experiments/brod_exit/wet_stone.gdshader")
const WATER := preload("res://scripts/experiments/klyaksa_diorama/lake_water.gdshader")

var stone_material := ShaderMaterial.new()
var moon: DirectionalLight3D
var lantern: OmniLight3D
var ink: OmniLight3D
var _ambient: Environment
var _edge_lights: Array[OmniLight3D] = []


func build(village: Walk) -> void:
	stone_material.shader = STONE
	var stone := _beveled_block()
	var ground: Array[Dictionary] = []
	var ruins: Array[Dictionary] = []
	var random := RandomNumberGenerator.new()
	random.seed = 31878
	for row: int in 35:
		var depth := -29.0 + row * .42
		for column: int in 19:
			var side := (column - 9.0) * .49 + (row % 2 - .5) * .205
			var edge := absf(side) > 3.65
			if edge and random.randf() < .24:
				continue
			var at := Vector3(side + random.randf_range(-.034, .034),
				random.randf_range(.089, .111), depth + random.randf_range(-.035, .035))
			var extent := Vector3(random.randf_range(.45, .52), random.randf_range(.046, .089), random.randf_range(.36, .44))
			_add_stone(ground, at, extent, random.randf_range(-.11, .11), random.randf_range(.62, 1.0))
	for bank: float in [-1, 1]:
		for i: int in 18:
			var at := Vector3(bank * random.randf_range(4.62, 5.34), .18, random.randf_range(-27.0, -16.0))
			_add_stone(ruins, at, Vector3(.38, random.randf_range(.13, .42), .35), random.randf_range(-.5, .5), .55)

	_build_bridge(ruins, random)
	_add_batch(stone, ground, false)
	_add_batch(stone, ruins, true)
	_build_backwater()

	moon = village.get_node("Moon")
	moon.light_color = Color("#d1def6")
	moon.rotation_degrees = Vector3(-41, -32, 0)
	moon.directional_shadow_max_distance = 31.0
	moon.shadow_blur = 1.6
	var world := village.get_node("Twilight") as WorldEnvironment
	world.environment = world.environment.duplicate()
	_ambient = world.environment
	_ambient.background_color = Color("#181e31")
	_ambient.ambient_light_color = Color("#8b91af")
	_ambient.ambient_light_energy = .58
	stone_material.set_shader_parameter("moon_direction", moon.global_basis.z)

	lantern = _lantern(Vector3(-4.9, 0, -21.7), 3.7, 10.3)
	_lantern(Vector3(-3.15, 0, -27.15), .95, 5.2)
	_lantern(Vector3(3.2, 0, -27.15), .77, 4.9)
	_add_edge_light(Vector3(4.8, 1.9, -20.2), 1.35, 5.9)
	_add_edge_light(Vector3(-2.1, 2.7, -29.1), 1.20, 7.2)
	ink = OmniLight3D.new()
	ink.light_color = Color("#dc55d2")
	ink.omni_range = 5.1
	ink.omni_attenuation = 1.58
	add_child(ink)


func configure(values: Dictionary) -> void:
	var cold := float(values["cold"]) * .01
	var warm := float(values["warm"]) * .01
	var quality := int(values["shadows"])
	moon.light_energy = 1.10 * cold
	moon.shadow_enabled = quality > 0
	moon.shadow_blur = 1.65 if quality == 1 else .8
	_ambient.ambient_light_energy = .27 + cold * .31
	for lamp: Node in get_children():
		if lamp is OmniLight3D and lamp.has_meta("base_energy"):
			lamp.light_energy = float(lamp.get_meta("base_energy")) * warm
			lamp.shadow_enabled = quality > 1 and lamp == lantern
	for edge: OmniLight3D in _edge_lights:
		edge.light_energy = float(edge.get_meta("cold_energy")) * cold
	var reflections := float(values["reflections"]) * .01
	stone_material.set_shader_parameter("warmth", warm)
	stone_material.set_shader_parameter("reflection_strength", reflections)
	stone_material.set_shader_parameter("ambient_contact", values["ao"] * .01)
	stone_material.set_shader_parameter("cold_light", cold)


func animate(at: Vector3, presence: float) -> void:
	ink.position = at + Vector3.UP * .44
	ink.light_energy = 1.20 * presence
	stone_material.set_shader_parameter("lantern_position", lantern.global_position)
	stone_material.set_shader_parameter("ink_position", ink.global_position)
	stone_material.set_shader_parameter("magic", presence)


func _add_edge_light(at: Vector3, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("#bbcce9")
	light.omni_range = reach
	light.omni_attenuation = 1.75
	light.set_meta("cold_energy", energy)
	add_child(light)
	_edge_lights.append(light)


func _build_bridge(blocks: Array[Dictionary], random: RandomNumberGenerator) -> void:
	for pillar: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		for level: int in 7:
			_add_stone(blocks, Vector3(pillar + random.randf_range(-.045, .045), .17 + level * .33, -28.35),
				Vector3(.67, .352, 1.02), random.randf_range(-.035, .035), random.randf_range(.36, .76))
	for span: float in [-4.5, -1.5, 1.5, 4.5]:
		for piece: int in 11:
			var angle := PI * piece / 10.0
			var at := Vector3(span + cos(angle) * 1.47, 2.02 + sin(angle) * 1.39, -28.35)
			var transform := Transform3D(Basis(Vector3.BACK, angle - PI * .5).scaled_local(Vector3(.46, .40, .98)), at)
			blocks.append({"transform": transform, "tone": random.randf_range(.39, .74)})
	for block: int in 23:
		if block in [1, 7, 18]:
			continue
		var at := Vector3((block - 11.0) * .56, 3.60 + random.randf_range(-.070, .075), -28.35)
		_add_stone(blocks, at, Vector3(.57, .33, 1.16), random.randf_range(-.025, .025), .53)


func _build_backwater() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(18, 11)
	var material := ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("ink_presence", 0.0)
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.position = Vector3(0, .132, -34.2)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.material_override = material
	add_child(surface)


func _lantern(at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#332523")
	wood.roughness = .86
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#322624")
	iron.roughness = .52
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color("#ffc46b")
	glass.emission_enabled = true
	glass.emission = Color("#ffb064")
	glass.emission_energy_multiplier = 1.4
	_box(at + Vector3(-.26, .98, 0), Vector3(.15, 2.0, .17), wood)
	_box(at + Vector3(-.01, 1.93, 0), Vector3(.71, .12, .16), wood)
	_box(at + Vector3(.24, 1.62, 0), Vector3(.15, .26, .15), glass)
	_box(at + Vector3(.24, 1.78, 0), Vector3(.28, .079, .28), iron)
	_box(at + Vector3(.24, 1.46, 0), Vector3(.24, .068, .24), iron)
	for x: float in [-.092, .092]:
		for z: float in [-.092, .092]:
			_box(at + Vector3(.24 + x, 1.62, z), Vector3(.028, .32, .028), iron)
	var light := OmniLight3D.new()
	light.position = at + Vector3(.31, 1.59, .10)
	light.light_color = Color("#ffc46b")
	light.omni_range = reach
	light.omni_attenuation = 1.56
	light.set_meta("base_energy", energy)
	add_child(light)
	return light


func _box(at: Vector3, extent: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	add_child(node)


func _add_stone(list: Array[Dictionary], at: Vector3, extent: Vector3, yaw: float, tone: float) -> void:
	list.append({"transform": Transform3D(Basis(Vector3.UP, yaw).scaled_local(extent), at), "tone": tone})


func _add_batch(mesh: Mesh, blocks: Array[Dictionary], cast_shadow: bool) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = blocks.size()
	for i: int in blocks.size():
		batch.set_instance_transform(i, blocks[i]["transform"])
		var tone: float = blocks[i]["tone"]
		batch.set_instance_color(i, Color(tone, tone, lerpf(tone, 1.0, .17)))
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	visual.material_override = stone_material
	if not cast_shadow:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _beveled_block() -> ArrayMesh:
	var edge := PackedVector2Array([Vector2(-.37, -.5), Vector2(.37, -.5), Vector2(.5, -.37),
		Vector2(.5, .37), Vector2(.37, .5), Vector2(-.37, .5), Vector2(-.5, .37), Vector2(-.5, -.37)])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		_triangle(tool, Vector3.ZERO + Vector3.UP * .5, _corner(a, .89, .5), _corner(b, .89, .5), Vector3.UP)
		for level: int in 3:
			var ys := [-.5, -.35, .29, .5]
			var widths := [.83, 1.0, 1.0, .89]
			var lower_a := _corner(a, widths[level], ys[level])
			var lower_b := _corner(b, widths[level], ys[level])
			var upper_a := _corner(a, widths[level + 1], ys[level + 1])
			var upper_b := _corner(b, widths[level + 1], ys[level + 1])
			var outward := (upper_a - lower_a).cross(lower_b - lower_a).normalized()
			if outward.dot(Vector3(a.x + b.x, 0, a.y + b.y)) < 0:
				outward = -outward
			_triangle(tool, lower_a, upper_a, upper_b, outward)
			_triangle(tool, lower_a, upper_b, lower_b, outward)
	return tool.commit()


func _corner(point: Vector2, width: float, y: float) -> Vector3:
	return Vector3(point.x * width, y, point.y * width)


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	for point: Vector3 in [a, b, c]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(point.x, point.z) + Vector2.ONE * .5)
		tool.add_vertex(point)
