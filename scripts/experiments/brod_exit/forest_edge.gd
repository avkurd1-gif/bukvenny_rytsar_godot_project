extends Node3D

var _random := RandomNumberGenerator.new()
var _bark: Array[Dictionary] = []
var _crowns: Array[Dictionary] = []
var _grass: Array[Dictionary] = []
var _rocks: Array[Dictionary] = []


func _ready() -> void:
	_random.seed = 50342
	for row: int in 3:
		for column: int in 15:
			var x := (column - 7) * 1.65 + _random.randf_range(-.67, .67)
			var z := -27.1 - row * 4.0 + _random.randf_range(-1.3, .8)
			if row == 0 and absf(x) < 1.5:
				continue
			_tree(Vector3(x, 0, z), _random.randf_range(3.2, 6.8), column % 4 != 0)
	_tree(Vector3(-5.65, 0, -22.45), 5.2, false)
	_tree(Vector3(5.55, 0, -25.10), 4.7, false)
	_tree(Vector3(6.7, 0, -19.35), 4.1, false)
	for side: int in [-1, 1]:
		for i: int in 72:
			var point := Vector3(side * _random.randf_range(4.7, 7.3), .10, _random.randf_range(-29.5, -15.1))
			_scatter(point)
		for index: int in 18:
			var at := Vector3(side * _random.randf_range(4.29, 4.86), .148, _random.randf_range(-25.8, -15.6))
			_tuft(at, _random.randf_range(.13, .31))
	for i: int in 63:
		_scatter(Vector3(_random.randf_range(-8, 8), .085, _random.randf_range(-36.0, -25.3)))

	var trunk := CylinderMesh.new()
	trunk.top_radius = .29
	trunk.bottom_radius = .50
	trunk.radial_segments = 8
	trunk.rings = 1
	trunk.height = 1.0
	_batch(trunk, _bark, .88, true)
	_batch(_crown_mesh(), _crowns, .93, false)

	var rock := SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 3
	rock.radius = .5
	rock.height = 1.0
	_batch(rock, _rocks, .79, true)
	_batch(_tuft_mesh(), _grass, .95, false)


func _tree(at: Vector3, height: float, conifer: bool) -> void:
	var tip := at + Vector3(_random.randf_range(-.66, .7), height, _random.randf_range(-.43, .43))
	var bend := at.lerp(tip, .48) + Vector3(_random.randf_range(-.22, .22), .04, 0)
	var bark := Color("#28232e").lerp(Color("#544137"), _random.randf() * .48)
	_limb(at, bend, height * .096, bark)
	_limb(bend, tip, height * .059, bark.darkened(.12))
	if conifer:
		for storey: int in 4:
			var center := at.lerp(tip, .44 + storey * .146)
			var width := height * (.209 - storey * .033) * _random.randf_range(.89, 1.11)
			var needles := Color("#142022").lerp(Color("#283a31"), _random.randf() * .76)
			_place(_crowns, center, Vector3(width, height * .31, width * .89), _random.randf() * TAU, needles)
	else:
		for j: int in 5:
			var compass := Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU)
			var fork := at.lerp(tip, .45 + .072 * j)
			var mid := fork + compass * height * _random.randf_range(.14, .26) + Vector3.UP * .30
			var end := mid + compass.rotated(Vector3.UP, _random.randf_range(-.33, .33)) * height * .10 + Vector3.UP * .51
			_limb(fork, mid, height * .030, bark)
			_limb(mid, end, height * .016, bark)
			if j % 3 != 0:
				var leaves := Color("#25302b").lerp(Color("#565039"), _random.randf_range(.2, .61))
				var angle := _random.randf() * TAU
				var crown_size := height / 4.0
				_place(_crowns, end, Vector3(.66, .64, .62) * crown_size, angle, leaves)
				_place(_crowns, end + compass * .44 * crown_size - Vector3.UP * .12,
					Vector3(.45, .46, .42) * crown_size, angle + .45, leaves.darkened(.16))
		for j: int in 3:
			var angle := TAU * j / 3.0
			var end := at + Vector3(cos(angle), .04, sin(angle)) * .64
			_limb(at + Vector3.UP * .25, end, .17, bark)


func _scatter(at: Vector3) -> void:
	var span := _random.randf_range(.17, .58)
	_tuft(at, span)
	if _random.randf() < .61:
		var stone := Color("#454650").lerp(Color("#77716a"), _random.randf_range(.1, .63))
		_place(_rocks, at + Vector3(.19, .01, -.07), Vector3(span, span * .53, span * .79),
			_random.randf() * TAU, stone)
		if _random.randf() < .36:
			_place(_rocks, at + Vector3(.19, span * .23, -.075), Vector3(span * .45, span * .14, span * .41),
				_random.randf() * TAU, Color("#555d38"))


func _tuft(at: Vector3, size: float) -> void:
	var grass := Color("#37463b").lerp(Color("#7b8658"), _random.randf() * .77)
	_place(_grass, at, Vector3(size * 1.06, size * 1.30, size), _random.randf() * TAU, grass)


func _place(batch: Array[Dictionary], at: Vector3, size: Vector3, yaw: float, tint: Color) -> void:
	batch.append({"transform": Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at), "color": tint})


func _limb(start: Vector3, end: Vector3, width: float, tint: Color) -> void:
	var up := start.direction_to(end)
	var tangent := up.cross(Vector3.BACK).normalized()
	var basis := Basis(tangent, up, tangent.cross(up)).scaled_local(Vector3(width, start.distance_to(end), width))
	_bark.append({"transform": Transform3D(basis, (start + end) * .5), "color": tint})


func _batch(mesh: Mesh, entries: Array[Dictionary], roughness: float, casts_shadow: bool) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = entries.size()
	for i: int in entries.size():
		multimesh.set_instance_transform(i, entries[i]["transform"])
		multimesh.set_instance_color(i, entries[i]["color"])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.layers = 3
	node.material_override = material
	if not casts_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _crown_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 24:
		var next := (i + 1) % 24
		var lower := _crown_ring(i, -.33, .85, .17)
		var adjacent := _crown_ring(next, -.33, .85, .17)
		var middle := _crown_ring(i, .09, .53, .13)
		var forward := _crown_ring(next, .09, .53, .13)
		var high := _crown_ring(i, .35, .29, .08)
		var high_adjacent := _crown_ring(next, .35, .29, .08)
		for point: Vector3 in [lower, middle, forward, lower, forward, adjacent, middle, high, high_adjacent,
				middle, high_adjacent, forward, high, Vector3(.1, .63, -.14), high_adjacent]:
			mesh.add_vertex(point)
	mesh.generate_normals()
	return mesh.commit()


func _crown_ring(index: int, height: float, width: float, irregularity: float) -> Vector3:
	var angle := index * TAU / 24.0
	var radius := width + irregularity * sin(index * 2.98 + height * 8.0)
	return Vector3(cos(angle) * radius, height + irregularity * sin(index * 4.3), sin(angle) * radius)


func _tuft_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 6:
		var axis := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var side := axis.cross(Vector3.UP)
		var lower := .09 * axis
		var middle := axis * (.18 + .052 * i) + Vector3.UP * (.44 + .037 * i)
		var top := middle + (axis * .27 + Vector3.UP * .32)
		var a := lower + side * .086
		var b := lower - side * .086
		var c := middle + side * .048
		var d := middle - side * .048
		for point: Vector3 in [a, b, d, a, d, c, c, d, top]:
			mesh.add_vertex(point)
	mesh.generate_normals()
	return mesh.commit()
