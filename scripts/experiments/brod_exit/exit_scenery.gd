extends Node3D

const Walk := preload("res://scripts/exploration_walk/brod_walk.gd")
const OPPOSITE_HOUSE := preload("res://scripts/experiments/brod_exit/opposite_house.gd")
const FOREST := preload("res://scripts/experiments/brod_exit/forest_edge.gd")
const STONE := preload("res://scripts/experiments/brod_exit/wet_stone.gdshader")
const WATER := preload("res://scripts/experiments/klyaksa_diorama/lake_water.gdshader")
const CENTRAL_RUIN := AABB(FOREST.CLEARING_TREE + Vector3(-1.41, -.01, -1.56), Vector3(2.82, 3.02, 3.12))

var stone_material := ShaderMaterial.new()
var moon: DirectionalLight3D
var lantern: OmniLight3D
var _lantern_beam: SpotLight3D
var _forest: FOREST
var _right_house: OPPOSITE_HOUSE
var _infection_lights: Array[OmniLight3D] = []
var ink: OmniLight3D
var _ambient: Environment
var _glass: StandardMaterial3D
var _backwater: ShaderMaterial
var _warmth := 1.0
var _flicker := .52
var _ink_strength := 1.0
var _ink_attack := .36


func build(village: Walk) -> void:
	var props_batch := preload("res://scripts/experiments/klyaksa_diorama/edge_props.gd").new()
	props_batch.road()
	props_batch.finish(self)
	stone_material.shader = STONE
	var stone := _beveled_block()
	var ground: Array[Dictionary] = []
	var ruins: Array[Dictionary] = []
	var random := RandomNumberGenerator.new()
	random.seed = 31878
	for row: int in 42:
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

	_add_batch(stone, ground, false)
	_add_batch(stone, ruins, true)
	_build_backwater()
	var buildings := village.get_node("Village/Buildings") as MeshInstance3D
	_remove_central_ruin(buildings)
	_right_house = OPPOSITE_HOUSE.new()
	_right_house.name = "OppositeHouse"
	add_child(_right_house)
	_right_house.build(buildings.mesh)
	_add_infection_light(Vector3(-4.42, 1.41, -17.90), 2.22)
	_add_infection_light(OPPOSITE_HOUSE.FACADE_PATCH + Vector3(-.18, -.11, .08), 2.05)
	_forest = FOREST.new()
	add_child(_forest)

	moon = village.get_node("Moon")
	moon.directional_shadow_max_distance = 42.0
	moon.shadow_blur = 1.65
	var world := village.get_node("Twilight") as WorldEnvironment
	world.environment = world.environment.duplicate()
	_ambient = world.environment
	_ambient.background_color = Color("#101a28")
	_ambient.ambient_light_color = Color("#788ba7")
	(village.get_node("TavernLantern") as OmniLight3D).hide()

	lantern = _lantern(Vector3(-4.9, 0, -21.7))
	_lantern_beam = SpotLight3D.new()
	_lantern_beam.position = lantern.position
	_lantern_beam.spot_angle = 43.0
	_lantern_beam.spot_angle_attenuation = 1.4
	_lantern_beam.spot_attenuation = 1.45
	add_child(_lantern_beam)
	var road := to_global(lantern.position + Vector3(1.28, -1.53, 2.65))
	_lantern_beam.look_at(road)
	ink = OmniLight3D.new()
	ink.light_color = Color("#e849e1")
	ink.omni_attenuation = 1.65
	add_child(ink)


func _remove_central_ruin(buildings: MeshInstance3D) -> void:
	# The distant ruin is part of the village's shared masonry surface.
	var source := buildings.mesh as ArrayMesh
	for surface: int in source.get_surface_count():
		var material := source.surface_get_material(surface)
		if material == null or material.resource_name != "tile_2":
			continue
		var data := source.surface_get_arrays(surface)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(points.size())
			for i: int in indices.size():
				indices[i] = i
		var kept := PackedInt32Array()
		for i: int in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			if CENTRAL_RUIN.has_point(points[a]) and CENTRAL_RUIN.has_point(points[b]) and CENTRAL_RUIN.has_point(points[c]):
				continue
			kept.append(a)
			kept.append(b)
			kept.append(c)
		if kept.size() == indices.size():
			return
		data[Mesh.ARRAY_INDEX] = kept
		var edited := source.duplicate() as ArrayMesh
		edited.shadow_mesh = null
		edited.surface_remove(surface)
		var new_surface := edited.get_surface_count()
		edited.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		edited.surface_set_material(new_surface, material)
		edited.surface_set_name(new_surface, source.surface_get_name(surface))
		buildings.mesh = edited
		return


func configure(values: Dictionary) -> void:
	var cold := float(values["cold"]) * .01
	var quality := int(values["shadows"])
	moon.rotation_degrees = Vector3(-float(values["moon_elevation"]), values["moon_azimuth"], 0)
	moon.light_color = values["moon_color"]
	moon.light_energy = 1.85 * cold
	moon.shadow_enabled = quality > 0
	moon.shadow_blur = 3.1 if quality == 1 else 1.4
	moon.shadow_opacity = .71
	_backwater.set_shader_parameter("moon_direction", moon.global_basis.z)
	_backwater.set_shader_parameter("cold_light", cold * .30)
	_backwater.set_shader_parameter("reflection_strength", values["reflections"] * .0042)
	_ambient.ambient_light_energy = float(values["ambient"]) * .01
	lantern.light_color = (values["lantern_color"] as Color).lerp(Color("#ff8c29"), .58)
	_lantern_beam.light_color = lantern.light_color
	_lantern_beam.spot_range = float(values["lantern_range"]) * 1.04
	_forest.configure(values)
	_right_house.configure_infection(values)
	var infection := float(values["corruption_light"]) * .01 if values["corruption"] and values["corruption_patches"] > 0 else 0.0
	for lamp: OmniLight3D in _infection_lights:
		lamp.visible = infection > .001
		lamp.light_energy = infection * .86
	stone_material.set_shader_parameter("moon_direction", moon.global_basis.z)
	stone_material.set_shader_parameter("moon_color", moon.light_color)
	stone_material.set_shader_parameter("cold", cold)
	stone_material.set_shader_parameter("lantern_position", lantern.global_position)
	stone_material.set_shader_parameter("lantern_color", lantern.light_color)
	lantern.omni_range = values["lantern_range"]
	_warmth = float(values["warm"]) * .01
	_flicker = float(values["flicker"]) * .01
	_ink_strength = float(values["ink_light"]) * .01
	_ink_attack = float(values["ink_attack"]) * .01
	ink.omni_range = values["ink_range"]
	stone_material.set_shader_parameter("wetness_strength", values["wetness"] * .01)
	stone_material.set_shader_parameter("reflection_strength", values["glints"] * .01 * values["reflections"] * .01)
	stone_material.set_shader_parameter("ambient_contact", values["ao"] * .01)
	stone_material.set_shader_parameter("corruption_range", values["corruption_range"])
	stone_material.set_shader_parameter("corruption_strength", values["corruption_light"] * .01 if values["corruption"] else 0.0)
	_glass.albedo_color = (values["lantern_color"] as Color).lerp(Color("#ffe1a0"), .55)


func animate(at: Vector3, presence: float, attack: float, clock: float, stains: PackedVector4Array) -> void:
	ink.position = at + Vector3.UP * .44
	ink.light_energy = 1.68 * _ink_strength * presence * (1.0 + attack * _ink_attack)
	var flutter := sin(clock * 4.1 + sin(clock * 1.17)) * .051 + sin(clock * 9.7) * .029
	var strength := _warmth * (1.0 + flutter * _flicker)
	lantern.light_energy = 6.9 * strength
	_lantern_beam.light_energy = 9.0 * strength
	_glass.emission_energy_multiplier = 2.6 * strength
	stone_material.set_shader_parameter("lamp_wetness", strength)
	stone_material.set_shader_parameter("ink_position", ink.global_position)
	stone_material.set_shader_parameter("magic", ink.light_energy * .51)
	stone_material.set_shader_parameter("stains", stains)


func _add_infection_light(at: Vector3, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color("#ab49db")
	lamp.omni_range = reach
	lamp.omni_attenuation = 2.25
	lamp.light_specular = .45
	add_child(lamp)
	_infection_lights.append(lamp)


func _build_backwater() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(18, 11)
	_backwater = ShaderMaterial.new()
	_backwater.shader = WATER
	_backwater.set_shader_parameter("ink_center", Vector3(0, 0, 60))
	_backwater.set_shader_parameter("warm_light", 0.0)
	_backwater.set_shader_parameter("knight_shadow_quality", 0)
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.position = Vector3(0, .132, -34.2)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.material_override = _backwater
	add_child(surface)


func _lantern(at: Vector3) -> OmniLight3D:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#332523")
	wood.roughness = .86
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#322624")
	iron.roughness = .52
	_glass = StandardMaterial3D.new()
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.albedo_color = Color("#ffc46b")
	_glass.emission_enabled = true
	_glass.emission = Color("#ffb064")
	_glass.emission_energy_multiplier = 1.4
	_box(at + Vector3(-.26, .98, 0), Vector3(.15, 2.0, .17), wood)
	_box(at + Vector3(-.01, 1.93, 0), Vector3(.71, .12, .16), wood)
	_box(at + Vector3(.24, 1.62, 0), Vector3(.15, .26, .15), _glass)
	_box(at + Vector3(.24, 1.78, 0), Vector3(.28, .079, .28), iron)
	_box(at + Vector3(.24, 1.46, 0), Vector3(.24, .068, .24), iron)
	for x: float in [-.092, .092]:
		for z: float in [-.092, .092]:
			_box(at + Vector3(.24 + x, 1.62, z), Vector3(.028, .32, .028), iron)
	var light := OmniLight3D.new()
	light.position = at + Vector3(.31, 1.59, .10)
	light.light_color = Color("#ffc46b")
	light.omni_attenuation = 1.56
	add_child(light)
	return light


func _box(at: Vector3, extent: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = material
	node.layers = 3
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
	if cast_shadow:
		visual.layers = 3
	else:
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
