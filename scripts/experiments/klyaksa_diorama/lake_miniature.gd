extends Node3D
## Visual dressing for the second lake experiment. The original arena owns gameplay.

const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const Framing := preload("res://scripts/experiments/arena_framing.gd")
const OPTICS := preload("res://scripts/experiments/klyaksa_diorama/lake_lens.gdshader")
const GRADE := preload("res://scripts/experiments/diorama/diorama_grade.gdshader")
const Bed := preload("res://scripts/experiments/klyaksa_diorama/lake_bed.gd")
const KNIGHT_LIGHT := preload("res://scripts/experiments/klyaksa_diorama/lake_knight_light.gdshader")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const KnightFrames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const STONE := preload("res://scripts/experiments/klyaksa_diorama/shore_stone.gdshader")
const PAINTING := preload("res://assets/battle_lab/backdrops/black-lake-painted.png")
const LANTERN_POINTS := [Vector3(-6.9, .92, -12.4), Vector3(6.35, .78, -17.3)]
const MOON_ON_SKYLINE := Vector2(225.0 / 1024.0, 35.0 / 125.0)
const SAGE := [Color("#324642"), Color("#58624b"), Color("#77735c"), Color("#9a7954")]
const ISLE := [Vector3(-9.85,.01,-10.51),Vector3(-6.88,.0,-12.52),
	Vector3(6.41,.03,-16.71),Vector3(9.12,.02,-13.68),Vector3(10.21,.04,-9.66),Vector3(-3.47,.01,-18.54)]
const BANK_LIGHT_LAYER := 6

var _focus: ShaderMaterial
var _grade: ShaderMaterial
var _water: ShaderMaterial
var _environment: Environment
var _moon: DirectionalLight3D
var _shore_key: SpotLight3D
var _shore_fill: SpotLight3D
var _far_bank: SpotLight3D
var _skyline: ShaderMaterial
var _lamps: Array[OmniLight3D] = []
var _glass := StandardMaterial3D.new()
var _knight_material: ShaderMaterial
var _ink_material: ShaderMaterial
var _ink_light := OmniLight3D.new()
var _stones: Array[ShaderMaterial] = []
var _foot_ripples := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])
var _last_step := Vector2.INF
var _next_ripple := 0
var _painted_lake := false


func build(lake: Node3D, focus: ShaderMaterial, grade: ShaderMaterial, water: ShaderMaterial,
		painted_knight: bool, painted_lake := true) -> void:
	_painted_lake = painted_lake
	_focus = focus
	_grade = grade
	_water = water
	_focus.shader = OPTICS
	_grade.shader = GRADE
	_focus.set_shader_parameter("painted_background", _painted_lake)
	_water.set_shader_parameter("miniature", true)
	_water.set_shader_parameter("wave_normals", _water_normal_map())
	_water.set_shader_parameter("shore_light", LANTERN_POINTS[0])
	_water.set_shader_parameter("far_light", LANTERN_POINTS[1])
	var world := lake.get_node("Light") as WorldEnvironment
	world.environment = world.environment.duplicate()
	_environment = world.environment
	_environment.background_color = Color("#181e31")
	_environment.ambient_light_color = Color("#8b91af")
	_prepare_moon(lake)
	if _painted_lake:
		# Use the plate for scenery only. Keep the actual water surface, depth
		# buffer, foot positions and all interactive effects in world space.
		(lake.get_node("Shore") as Node3D).hide()
		_water.set_shader_parameter("lake_paint", PAINTING)
		_water.set_shader_parameter("painted_lake", true)
		var sky := lake.get_node("Skyline") as MeshInstance3D
		_skyline = _water.duplicate() as ShaderMaterial
		_skyline.set_shader_parameter("sky_pass", true)
		sky.material_override = _skyline
		sky.extra_cull_margin = 110.0
		_prepare_actor_lighting(lake, painted_knight)
		return
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass.albedo_color = Color("#ffc279")
	_glass.emission_enabled = true
	_glass.emission = Color("#ff994e")

	var rng := RandomNumberGenerator.new()
	rng.seed = 925041
	var foreground := _add_banks(rng)
	var original := lake.get_node("Shore/WetShore") as MultiMeshInstance3D
	_stones.assign([original.multimesh.mesh.material, foreground.multimesh.mesh.material])
	for material: ShaderMaterial in _stones:
		material.set_shader_parameter("wet_lake", true)
		material.set_shader_parameter("moon_direction", _moon.global_basis.z)
	_water.set_shader_parameter("bed_map", Bed.bake([original, foreground]))
	_water.set_shader_parameter("bed_bounds", Vector4(Bed.AREA.position.x, Bed.AREA.position.y,
		Bed.AREA.size.x, Bed.AREA.size.y))
	_prepare_actor_lighting(lake, painted_knight)
	var props_batch := preload("res://scripts/experiments/klyaksa_diorama/edge_props.gd").new()
	props_batch.jetty()
	var grove := preload("res://scripts/experiments/klyaksa_diorama/edge_props.gd").new()
	_wetland(grove)
	grove.finish(self,true)
	props_batch.finish(self)
	_add_lantern(Vector3(6.55,1.46,5.97))
	_water.set_shader_parameter("jetty",true)
	_add_reed_beds(rng)
	for point: Vector3 in LANTERN_POINTS:
		_add_lantern(point)

	# Reuse the lake's irregular tree geometry for the distant silhouette.
	var shore = lake.get_node("Shore")
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color("#28303a")
	bark.roughness = .93
	shore._tree(Vector3(-5.4, -.38, -22.4), Vector3(-.40, 4.3, .18), bark, true)
	shore._tree(Vector3(5.1, -.36, -22.2), Vector3(.43, 4.9, .12), bark, false)
	for side: float in [-1.0, 1.0]:
		var root := Vector3(side * 9.77, .08, 7.72)
		shore._limb(root, root + Vector3(-side * .62, -.01, -.29), .078, .041, bark)
		shore._limb(root + Vector3(-side * .62, -.01, -.29),
			root + Vector3(-side * 1.05, -.13, -.64), .041, .009, bark)
	for geometry: Node in shore.get_children():
		if geometry is GeometryInstance3D:
			geometry.set_layer_mask_value(BANK_LIGHT_LAYER, true)
	foreground.set_layer_mask_value(BANK_LIGHT_LAYER, true)
	_shore_key = _bank_light("ShoreKey", Vector3(-7.3, 5.2, 1.8), Vector3(-10.8, .15, -3.2), Color("#c6d9fc"))
	_shore_fill = _bank_light("ShoreFill", Vector3(7.7, 4.7, 3.6), Vector3(11.0, .35, -1.6), Color("#b1c6f4"))
	_far_bank = _bank_light("FarBank", Vector3(-3.1, 5.6, -16.9), Vector3(-6.3, .50, -22.5), Color("#a0b7ec"))


func _prepare_moon(lake: Node3D) -> void:
	var skyline := lake.get_node("Skyline") as MeshInstance3D
	_skyline = skyline.material_override.duplicate() as ShaderMaterial
	skyline.material_override = _skyline
	_skyline.set_shader_parameter("lake_air", true)
	_skyline.set_shader_parameter("moon_uv", MOON_ON_SKYLINE)

	# Read the painted bearing once from the authored camera, before any orbit.
	# The finite backdrop gives us azimuth only. Keep the key 37° above the lake.
	var camera := lake.get_node("Camera") as Camera3D
	var offset := (MOON_ON_SKYLINE - Vector2(.5, .5)) * (skyline.mesh as QuadMesh).size
	var bearing := skyline.to_global(Vector3(offset.x, -offset.y, 0.0)) - camera.global_position
	_moon = lake.get_node("Moon")
	_moon.light_color = Color("#d1def6")
	_moon.global_rotation = Vector3(deg_to_rad(-37.0), atan2(bearing.x, bearing.z), 0.0)
	_moon.directional_shadow_max_distance = 36.0
	_water.set_shader_parameter("moon_direction", _moon.global_basis.z)


func _bank_light(label: String, origin: Vector3, target: Vector3, tint: Color) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = label
	light.position = origin
	light.light_color = tint
	light.light_cull_mask = 1 << (BANK_LIGHT_LAYER - 1)
	light.spot_range = 14.0
	light.spot_attenuation = 1.15
	light.spot_angle = 51.0
	light.spot_angle_attenuation = .82
	add_child(light)
	light.look_at(target)
	return light


func _water_normal_map() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 61457
	noise.frequency = .054
	noise.fractal_octaves = 3
	var normals := NoiseTexture2D.new()
	normals.width = 128
	normals.height = 128
	normals.seamless = true
	normals.as_normal_map = true
	normals.bump_strength = 9.0
	normals.noise = noise
	return normals


func apply(settings: Dictionary) -> void:
	Profile.apply_optics(_focus, _grade, settings)
	var warm := float(settings["warm"]) * .01
	var cold := float(settings["cold"]) * .01
	var shadows := int(settings["shadows"])
	_moon.light_energy = cold * 1.35
	_moon.shadow_enabled = shadows > 0
	_moon.shadow_blur = 1.7 if shadows == 1 else .9
	_water.set_shader_parameter("knight_shadow_quality", shadows)
	_environment.ambient_light_energy = .27 + cold * .31
	if _painted_lake:
		_skyline.set_shader_parameter("cold_light", cold)
		_skyline.set_shader_parameter("warm_light", warm)
		_skyline.set_shader_parameter("mist_amount", settings["fog"] * .01)
		_skyline.set_shader_parameter("reflection_strength", settings["reflections"] * .01)
		_water.set_shader_parameter("mist_amount", settings["fog"] * .01)
	else:
		_shore_key.light_energy = cold * 4.90
		_shore_fill.light_energy = cold * 2.85
		_far_bank.light_energy = cold * 3.17
		_skyline.set_shader_parameter("moon_lift", cold)
	for material: ShaderMaterial in _stones:
		material.set_shader_parameter("moon_glint", cold)
	_glass.emission_energy_multiplier = warm * 1.56
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = warm * (.85 if lamp.position.z > 0 else 3.35)
	_focus.set_shader_parameter("lantern_position", LANTERN_POINTS[0])
	_focus.set_shader_parameter("lantern_strength", warm * 1.16)
	_water.set_shader_parameter("cold_light", cold)
	_water.set_shader_parameter("stone_microrelief", int(settings["quality"]) >= 1)
	_water.set_shader_parameter("warm_light", warm)
	_water.set_shader_parameter("reflection_strength", settings["reflections"] * .01)
	_focus.set_shader_parameter("lateral_blur", .92)
	_focus.set_shader_parameter("lake_air", true)
	_knight_material.set_shader_parameter("moon_light", cold)
	if _knight_material.shader == KnightMaterial.SHADER:
		_knight_material.set_shader_parameter("rim_light", .28 + cold * 1.02)
		_knight_material.set_shader_parameter("metal_highlights", .32 + cold * 1.38)
	if _ink_material != null:
		_ink_material.set_shader_parameter("metal_highlights", .36 + cold * .82)


func focus_camera(camera: Camera3D, field: PackedVector3Array, tilt: float) -> void:
	# Project the fixed world light onto both painted reliefs. Their normals
	# face the viewer, so retain a small front component even in backlight.
	var local_moon := camera.global_basis.inverse() * _moon.global_basis.z
	var key := Vector3(local_moon.x, local_moon.y, .52).normalized()
	_knight_material.set_shader_parameter("key_direction", key)
	if _ink_material != null:
		_ink_material.set_shader_parameter("key_direction", key)
	var center := Vector3(0, .9, -1.32)
	Framing.focus_on_field(_focus, camera, field, center, tilt, 4.30)
	var right := camera.global_basis.x
	var side_limits := Vector2.ZERO
	for point: Vector3 in field:
		var side := right.dot(point - center)
		side_limits = Vector2(minf(side_limits.x, side), maxf(side_limits.y, side))
	_focus.set_shader_parameter("field_sides", side_limits + Vector2(-1.30, 1.30))


func _prepare_actor_lighting(lake: Node3D, painted_knight: bool) -> void:
	var knight := lake.get_node("Knight") as Sprite3D
	var ink := lake.get_node("Klyaksa") as Sprite3D
	_ink_material = (ink.get_node("SpriteViewport/Actor") as Control).material as ShaderMaterial
	var atlas := knight.texture as AtlasTexture
	if painted_knight:
		_knight_material = KnightMaterial.make(atlas, KnightMaterial.LAKE_RELIEF)
	else:
		_knight_material = ShaderMaterial.new()
		_knight_material.shader = KNIGHT_LIGHT
		_knight_material.set_shader_parameter("frames", atlas.atlas)
		_knight_material.set_shader_parameter("texel", Vector2.ONE / atlas.atlas.get_size())
	knight.material_override = _knight_material
	_water.set_shader_parameter("knight_art", atlas.atlas)
	_water.set_shader_parameter("ink_art", ink.texture)
	_water.set_shader_parameter("ink_center", ink.global_position)
	_water.set_shader_parameter("ink_extent", ink.texture.get_size() * ink.pixel_size)
	_ink_light.position = ink.position
	_ink_light.light_color = Color("#dc55d2")
	_ink_light.omni_range = 10.1
	_ink_light.omni_attenuation = 1.55
	_ink_light.light_energy = 1.23
	add_child(_ink_light)
	for material: ShaderMaterial in _stones:
		material.set_shader_parameter("ink_origin", ink.global_position)


func sync_actors(knight: Sprite3D, camera: Camera3D, feet: Vector3, delta: float) -> void:
	var atlas := knight.texture as AtlasTexture
	var frame := KnightMaterial.frame_rect(atlas)
	var basis := camera.global_basis
	var toward := _ink_light.global_position - feet
	var reflected_side := Vector2(toward.dot(basis.x), -toward.dot(basis.y)).normalized()
	_knight_material.set_shader_parameter("frame_rect", frame)
	_knight_material.set_shader_parameter("tint", knight.modulate)
	_knight_material.set_shader_parameter("ink_side", reflected_side)
	_knight_material.set_shader_parameter("ink_light", exp(-toward.length() * .15) * .19)
	# Project the world-space silhouette from the boots, independently of camera tilt.
	var upright_center := feet + Vector3.UP * (KnightFrames.FEET.y - atlas.region.size.y * .5) * knight.pixel_size
	_water.set_shader_parameter("knight_center", upright_center)
	_water.set_shader_parameter("knight_right", basis.x)
	_water.set_shader_parameter("camera_right", basis.x)
	_water.set_shader_parameter("knight_cell", frame)
	_water.set_shader_parameter("knight_extent", atlas.region.size * knight.pixel_size)
	_update_foot_ripples(Vector2(feet.x, feet.z), delta)


func _update_foot_ripples(feet: Vector2, delta: float) -> void:
	for i: int in _foot_ripples.size():
		var ripple := _foot_ripples[i]
		ripple.z = minf(ripple.z + delta * 1.42, 1.0)
		_foot_ripples[i] = ripple
	if not _last_step.is_finite() or feet.distance_to(_last_step) > 2.8:
		_last_step = feet
	elif feet.distance_to(_last_step) >= .53:
		_foot_ripples[_next_ripple] = Vector4(feet.x, feet.y, 0.0, .84)
		_next_ripple = 1 - _next_ripple
		_last_step = feet
	_water.set_shader_parameter("knight_feet", feet)
	_water.set_shader_parameter("foot_ripples", _foot_ripples)


func _add_banks(rng: RandomNumberGenerator) -> MultiMeshInstance3D:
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
	bank.instance_count = 208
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
		if i >= 122:
			var delta := Vector3(rng.randf_range(-1.73,1.72),rng.randf_range(-.24,.04),rng.randf_range(-1.02,1.03))
			point = ISLE[(i-122)%ISLE.size()] + delta
			size *= 1.62-.57*delta.length()
		var stretch := Vector3(size * 1.40, size * rng.randf_range(.48, .72), size * 1.17)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-.2, .2), rng.randf() * TAU, .07))
		bank.set_instance_transform(i, Transform3D(turn.scaled_local(stretch), point))
		var tint := Color("#3d4658").lerp(Color("#6d6a64"), rng.randf() * .76)
		if i >= 122:
			tint = tint.lerp(Color("#435142"),.65)
		bank.set_instance_color(i, tint)
	var mesh := MultiMeshInstance3D.new()
	mesh.multimesh = bank
	add_child(mesh)
	return mesh


func _add_reed_beds(rng: RandomNumberGenerator) -> void:
	var reeds := SurfaceTool.new()
	reeds.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cluster: int in 151:
		var side := -1.0 if cluster % 2 == 0 else 1.0
		var center := Vector3(side * rng.randf_range(4.4, 10.1), -.07, rng.randf_range(6.3, 10.8))
		var reach := rng.randf_range(.46, 1.55)
		if cluster > 42:
			center = Vector3(rng.randf_range(-12.2, 12.2), -.16, rng.randf_range(-20.0, -14.1))
			reach *= .66
		if cluster >= 75:
			center = Vector3(side * rng.randf_range(7.7, 9.9), -.08, rng.randf_range(6.7, 10.1))
			reach *= .54
		if cluster >= 83:
			center = ISLE[(cluster-83)%ISLE.size()] + Vector3(rng.randf_range(-1.9,1.87),.12,rng.randf_range(-1.1,1.0))
			reach = rng.randf_range(.5,1.26)
			if cluster > 132:
				center = Vector3(side*rng.randf_range(9.99,11.38),-.08,rng.randf_range(-6.,3.84))
				reach *= 1.19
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
	mesh.set_layer_mask_value(BANK_LIGHT_LAYER, true)
	add_child(mesh)


func _add_lantern(point: Vector3) -> void:
	var iron := StandardMaterial3D.new()
	iron.roughness = .76
	iron.albedo_color = Color("#302a31")
	_box(Vector3(point.x, point.y * .46 - .10, point.z),
		Vector3(.10, point.y * .94, .10), iron)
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


func _wetland(batch: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=285
	var wood := Color("#3d3641")
	var willow := Color("#716355")
	# The three left crowns lean away from the moon's opening sightline.
	for tree: Vector4 in [Vector4(-13.35,-9.49,6.17,-1.85),Vector4(-7.05,-11.91,3.54,.65),
			Vector4(-7.93,-18.62,5.08,.75),Vector4(-3.22,-18.87,2.38,.67),
			Vector4(9.57,-13.71,5.72,-1.86),Vector4(10.51,-9.44,4.87,1.24),
			Vector4(6.85,-17.07,5.28,1.73),Vector4(8.13,-14.41,2.74,-.46)]:
		var root := Vector3(tree.x,.16,tree.y)
		var knee := root+Vector3(tree.w*.18,tree.z*.39,-.35)
		var fork := knee+Vector3(tree.w*.46,tree.z*.27,.26)
		var summit := root+Vector3(tree.w,tree.z,.19)
		var scale_factor := tree.z/5.
		batch.bar(root-Vector3.UP*.43,knee,.66*scale_factor,wood)
		batch.bar(knee,fork,.47*scale_factor,wood)
		batch.bar(fork,summit,.24*scale_factor,wood)
		for j in 5:
			var a := j*1.23+rng.randf()*.51
			var offset := Vector3(cos(a),0,sin(a))
			var hump := root + offset*rng.randf_range(.49,.94) + Vector3.UP*rng.randf_range(.18,.48)
			batch.bar(root+Vector3.UP*.82,hump,.29,wood)
			batch.bar(hump,hump+offset*rng.randf_range(.52,1.16)-Vector3.UP*.67,.18,wood)
		for j in 6:
			var direction := (-1. if j%2 else 1.) * (1. if tree.w > 0 else -1.)
			if tree.x < -6.0 and direction * tree.w < 0.0:
				direction *= .40
			var node := knee.lerp(fork,j*.39) if j<3 else fork.lerp(summit,(j-3)*.5)
			var elbow := node+Vector3(rng.randf_range(.51,1.86)*direction,rng.randf_range(.18,1.02),rng.randf_range(-1.1,.81))*scale_factor
			var end := elbow+Vector3(direction*rng.randf_range(.34,1.5),rng.randf_range(-.5,1.31),.14)
			batch.bar(node,elbow,(.21-.022*j)*scale_factor,wood)
			batch.bar(elbow,end,(.13-.013*j)*scale_factor,wood)
			for k in 3:
				var tip := elbow.lerp(end,.48*k)
				var twig := tip+Vector3(direction*rng.randf_range(-.25,.78),rng.randf_range(.29,1.14),-.41)
				batch.bar(tip,twig,.053,wood)
				batch.bar(twig,twig+Vector3(-direction*.35,.43,.22),.028,willow)
	for stump: Vector3 in [Vector3(-9.22,.19,-10.42),Vector3(9.51,.21,-12.75),Vector3(-4.46,.13,-18.45)]:
		var top := stump+Vector3(-signf(stump.x)*2.82,.12,1.19)
		batch.bar(stump,top,.41,wood)
		for j in 3:
			var limb := stump.lerp(top,.19+j*.31)
			batch.bar(limb,limb+Vector3(.32,.43+.2*j,.16),.14,willow)
	# Near silhouettes on the banks frame the clear water.
	for plume: Vector3 in [Vector3(-5.71,.16,6.71),Vector3(-7.76,.14,6.37),Vector3(8.33,.16,6.27)]:
		for j in 9:
			var base := plume + Vector3(rng.randf_range(-.78,.74),-.2,rng.randf_range(-.43,.47))
			var tip := base+Vector3(rng.randf_range(-.42,.39),rng.randf_range(.77,1.79),-.15)
			batch.bar(base,tip,.037,Color("#958759"))
			batch.bar(tip.lerp(base,.21),tip,.105,Color("#85553c"))
	var veil := ShaderMaterial.new()
	veil.shader=preload("res://scripts/experiments/klyaksa_diorama/air_ribbon.gdshader")
	veil.set_shader_parameter("strength",.46)
	veil.set_shader_parameter("tint",Color("#789cca"))
	veil.set_shader_parameter("wind",.073)
	for point: Vector4 in [Vector4(-7.2,.53,-8.22,8.48),Vector4(7.84,.45,-7.72,7.99),
			Vector4(2.94,.76,-13.36,12.76),Vector4(-4.78,.87,-15.71,13.43),Vector4(.63,1.05,-19.18,19.36)]:
		var band := QuadMesh.new()
		band.size=Vector2(point.w,1.95)
		var node := MeshInstance3D.new()
		node.mesh=band
		node.material_override=veil
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.position=Vector3(point.x,point.y,point.z)
		add_child(node)
