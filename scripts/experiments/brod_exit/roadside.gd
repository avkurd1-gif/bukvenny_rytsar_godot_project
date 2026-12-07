extends Node3D
## Static scenery outside the playable road. Materials and silhouettes also appear in puddles.

var _wood: Array[Dictionary] = []
var _roof: Array[Dictionary] = []
var _metal: Array[Dictionary] = []
var _staves: Array[Dictionary] = []
var _hoops: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = 90047
	_lodge()
	_fence()
	_wheel(Vector3(4.65, .56, -19.78))
	_barrel(Vector3(-5.41, .12, -20.48), 1.0)
	_barrel(Vector3(-5.20, .12, -19.73), .78)
	for side: int in [-1, 1]:
		for i: int in 140:
			var at := Vector3(side * _random.randf_range(3.88, 6.4), .153,
				_random.randf_range(-27.9, -15.8))
			var size := _random.randf_range(.032, .139)
			var color := Color("#674327").lerp(Color("#bf883e"), _random.randf())
			_add(_leaves, at, Vector3(size, size, size * .69),
				Basis(Vector3.UP, _random.randf() * TAU), color)

	_batch(BoxMesh.new(), _wood, .88, true)
	_batch(BoxMesh.new(), _roof, .58, true)
	_batch(BoxMesh.new(), _metal, .47, true)
	_batch(_cylinder(.44, .45, 14), _staves, .77, true)
	_batch(_cylinder(.50, .50, 16), _hoops, .43, false)
	_batch(_leaf_mesh(), _leaves, .85, false)


func _lodge() -> void:
	var center := Vector3(-7.69, 0.0, -19.65)
	var timber := Color("#352823")
	var dark := Color("#26212a")
	var board := Color("#4c392e")
	_box(_wood, center + Vector3(0, 1.13, 0), Vector3(3.30, 2.22, 4.55), dark)
	for i: int in 24:
		var color := dark.lerp(board, _random.randf_range(.21, .94))
		var z := (i - 11.5) * .185
		_box(_wood, center + Vector3(1.67, 1.14, z),
			Vector3(.075, _random.randf_range(2.12, 2.29), .174), color)
	for z: float in [-2.27, -.82, .83, 2.27]:
		_box(_wood, center + Vector3(1.74, 1.21, z), Vector3(.20, 2.50, .16), timber)
	_box(_wood, center + Vector3(1.74, .22, 0), Vector3(.19, .22, 4.64), timber)
	_box(_wood, center + Vector3(1.75, 2.32, 0), Vector3(.20, .21, 4.65), timber)
	_beam(_wood, center + Vector3(1.79, .35, -.70), center + Vector3(1.79, 2.23, .73), .125, timber)
	for side: int in [-1, 1]:
		var slope := Basis(Vector3.BACK, -side * .42)
		_add(_roof, center + Vector3(side * 1.02, 2.82, 0), Vector3(2.28, .105, 5.13),
			slope, Color("#262531"))
		for row: int in 8:
			for tile: int in 17:
				var over := row * .257
				var z := (tile - 8.0) * .303 + (row % 2 - .5) * .115
				var color := Color("#29252d").lerp(Color("#62535a"), _random.randf_range(.15, .81))
				var at := center + Vector3(side * over, 3.34 - over * .447, z)
				at.y += _random.randf_range(-.023, .017)
				_add(_roof, at, Vector3(.343, .056, _random.randf_range(.274, .302)), slope, color)
	var sill := center + Vector3(1.75, 1.24, -1.32)
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color("#d78b47")
	ember.emission_enabled = true
	ember.emission = Color("#d88032")
	ember.emission_energy_multiplier = .66
	var pane := MeshInstance3D.new()
	var glass := BoxMesh.new()
	glass.size = Vector3(.055, .61, .56)
	pane.mesh = glass
	pane.position = sill
	pane.layers = 3
	pane.material_override = ember
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	for dy: float in [-.33, 0, .33]:
		_box(_wood, sill + Vector3(.055, dy, 0), Vector3(.095, .065, .70), timber)
	for dz: float in [-.30, 0, .30]:
		_box(_wood, sill + Vector3(.055, 0, dz), Vector3(.095, .69, .057), timber)


func _fence() -> void:
	var color := Color("#504034")
	for i: int in 5:
		var at := Vector3(5.1 + i * .05, .13, -16.70 + i * .66)
		_add(_wood, at + Vector3.UP * .32, Vector3(.14, .72, .15),
			Basis(Vector3.RIGHT, _random.randf_range(-.12, .12)), color.darkened(_random.randf_range(0, .22)))
		if i < 4:
			_beam(_wood, at + Vector3.UP * .33, at + Vector3(.05, .40, .72), .081, color)
			_beam(_wood, at + Vector3.UP * .56, at + Vector3(.05, .60, .65), .073, color)


func _wheel(center: Vector3) -> void:
	var wheel_plane := Basis(Vector3.BACK, -.19)
	var timber := Color("#654530")
	var iron := Color("#514948")
	var previous := center + wheel_plane * Vector3.UP * .49
	for i: int in range(1, 19):
		var angle := i * TAU / 18.0
		var point := center + wheel_plane * Vector3(0, cos(angle), sin(angle)) * .49
		_beam(_wood, previous, point, .071, timber)
		_beam(_metal, previous * 1.037 - center * .037, point * 1.037 - center * .037, .025, iron)
		previous = point
	for i: int in 8:
		var angle := TAU * i / 8.0
		_beam(_wood, center, center + wheel_plane * Vector3(0, cos(angle), sin(angle)) * .48, .045, timber)
	_add(_hoops, center, Vector3(.19, .185, .19), wheel_plane * Basis(Vector3.BACK, PI * .5), iron)


func _barrel(at: Vector3, size: float) -> void:
	var color := Color("#63462d")
	for i: int in 14:
		var angle := i * TAU / 14.0
		var offset := Vector3(cos(angle), 0, sin(angle)) * .237
		var at_stave := at + (offset + Vector3.UP * .33) * size
		var tint := color.lerp(Color("#94704a"), _random.randf() * .52)
		_add(_wood, at_stave, Vector3(.055, .59, .107) * size, Basis(Vector3.UP, -angle), tint)
	_add(_staves, at + Vector3.UP * .62 * size, Vector3(.49, .052, .49) * size, Basis.IDENTITY, color)
	for level: float in [.14, .37, .57]:
		_add(_hoops, at + Vector3.UP * level * size, Vector3(.56, .046, .56) * size,
			Basis.IDENTITY, Color("#494446"))


func _box(batch: Array[Dictionary], at: Vector3, extent: Vector3, tint: Color) -> void:
	_add(batch, at, extent, Basis.IDENTITY, tint)


func _beam(batch: Array[Dictionary], start: Vector3, end: Vector3, thickness: float, tint: Color) -> void:
	var up := start.direction_to(end)
	var tangent := up.cross(Vector3.RIGHT).normalized()
	_add(batch, (start + end) * .5, Vector3(thickness, start.distance_to(end), thickness),
		Basis(tangent, up, tangent.cross(up)), tint)


func _add(batch: Array[Dictionary], at: Vector3, extent: Vector3, rotation: Basis, tint: Color) -> void:
	batch.append({"transform": Transform3D(rotation.scaled_local(extent), at), "color": tint})


func _batch(mesh: Mesh, entries: Array[Dictionary], roughness: float, shadow: bool) -> void:
	var material := StandardMaterial3D.new()
	material.roughness = roughness
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = entries.size()
	for i: int in entries.size():
		batch.set_instance_transform(i, entries[i]["transform"])
		batch.set_instance_color(i, entries[i]["color"])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	visual.material_override = material
	visual.layers = 3
	if not shadow:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _cylinder(bottom: float, top: float, segments: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.height = 1.0
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.radial_segments = segments
	mesh.rings = 0
	return mesh


func _leaf_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := Vector3(-.46, 0, .03)
	var mid := Vector3(-.04, .13, .02)
	var tip := Vector3(.62, .14, -.02)
	var left := Vector3(0, .015, -.42)
	var right := Vector3(.07, .007, .38)
	for point: Vector3 in [stem, left, mid, mid, left, tip, stem, mid, right, mid, tip, right]:
		tool.add_vertex(point)
	tool.generate_normals()
	return tool.commit()
