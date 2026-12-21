extends Node3D
## Static library geometry uses shared materials and instanced detail batches.

const STONE := preload("res://scripts/experiments/library_diorama/library_stone.gdshader")
const GLASS := preload("res://scripts/experiments/library_diorama/library_glass.gdshader")
const RAY := preload("res://scripts/experiments/library_diorama/library_ray.gdshader")
const BANNER := preload("res://scripts/experiments/library_diorama/library_banner.gdshader")
const PROPS := preload("res://scripts/experiments/library_diorama/library_props.gdshader")
const CANDLE_LEFT := Vector3(-5.65, 1.97, 6.53)
const CANDLE_RIGHT := Vector3(5.9, 1.93, 6.61)
const BACK_WALL_Z := -10.0
const WINDOW_ORIGIN := Vector2(4.35, BACK_WALL_Z + .34)
# Direction of a single source through both windows. The Z component is one.
const MOON_RAY := Vector3(.34, -.33, 1.0)
const BOOKCASE_DEPTH := .95
const SIDE_ROW_OFFSET := 2.35
const BOOKS := ["#392039", "#53364a", "#292536", "#233447", "#663937", "#695042", "#44313a", "#383156"]

var floor_material := ShaderMaterial.new()
var ink: OmniLight3D
var candles: Array[OmniLight3D] = []
var environment := Environment.new()
var _stone := ShaderMaterial.new()
var _props := ShaderMaterial.new()
var _glass: Array[ShaderMaterial] = []
var _ray := ShaderMaterial.new()
var _flame := StandardMaterial3D.new()
var _random := RandomNumberGenerator.new()
var _detail: Array[Dictionary] = []
var _silk: Array[Dictionary] = []
var _flames: Array[Dictionary] = []
var _gold := Color("#9b6742")
var _ink_color := Color("#c034f0")
var _warmth := 1.0


func _ready() -> void:
	_random.seed = 42009
	floor_material.shader = STONE
	floor_material.set_shader_parameter("floor_stones", true)
	_stone.shader = STONE
	_stone.set_shader_parameter("floor_stones", false)
	_props.shader = PROPS
	for material: ShaderMaterial in [floor_material, _stone, _props]:
		material.set_shader_parameter("window_origin", WINDOW_ORIGIN)
		material.set_shader_parameter("moon_ray", MOON_RAY)
	_ray.shader = RAY
	_build_lights()
	_box(Vector3(0, -.18, -1), Vector3(24, .36, 27), floor_material, false)
	_build_back_wall()
	for side: int in [-1, 1]:
		_build_side(side)
	_build_foreground()
	_build_seal()
	_batch(_detail, false, _props)
	_batch(_silk, true)
	_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame.albedo_color = Color("#ffb44d")
	_flame.emission_enabled = true
	_flame.emission = Color("#ffe4a0")
	_flame.emission_energy_multiplier = 1.3
	_batch(_flames, false, _flame)


func _build_lights() -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#101327")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#afacd7")
	environment.ambient_light_energy = .41
	var ambience := WorldEnvironment.new()
	ambience.environment = environment
	add_child(ambience)
	for point: Vector3 in [CANDLE_LEFT, CANDLE_RIGHT]:
		candles.append(_light(point, Color("#ffaf54"), 6.85))
	for side in [-1,1]:
		_light(Vector3(side*4.45,3.8,-8.36),Color("#85afff"),7.60).light_energy = 3.32
	ink = _light(Vector3(0, 1.25, -3.4), _ink_color, 7.5)


func _light(at: Vector3, tint: Color, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.35
	lamp.position = at
	add_child(lamp)
	return lamp


func configure(values: Dictionary) -> void:
	var cold := float(values["cold"]) * .01
	_warmth = float(values["warm"]) * .01
	environment.ambient_light_energy = .34 + cold * .18
	for material: ShaderMaterial in [floor_material, _stone, _props]:
		material.set_shader_parameter("moonlight", cold)
	floor_material.set_shader_parameter("shadow_quality", int(values["shadows"]))
	floor_material.set_shader_parameter("candlelight", _warmth)
	_ray.set_shader_parameter("strength", cold * float(values["fog"]) * .021)
	for glass: ShaderMaterial in _glass:
		glass.set_shader_parameter("brightness", .30 + cold * .89)


func animate(clock: float, enemy: Vector3, strength: float, release: float) -> void:
	var flicker := 1.0 + .045 * sin(clock * 10.1) + .032 * sin(clock * 17.4)
	candles[0].light_energy = 2.29 * _warmth * flicker
	candles[1].light_energy = 1.22 * _warmth * (2.0 - flicker)
	_flame.emission_energy_multiplier = 2.75 * flicker * _warmth
	ink.position = enemy + Vector3.UP * 1.0
	ink.light_energy = strength * (3.45 + release * .44)
	floor_material.set_shader_parameter("ink_position", enemy)
	floor_material.set_shader_parameter("ink_light", strength)


func _build_back_wall() -> void:
	var z := BACK_WALL_Z
	_box(Vector3(0, .62, z), Vector3(24, 1.26, .64), _stone, false)
	_box(Vector3(0, 8.74, z), Vector3(24, 3.35, .64), _stone, false)
	_box(Vector3(0, 4.34, z), Vector3(4.85, 6.25, .65), _stone, false)
	# A crest of silver silk between the two lancet windows.
	_web(Vector3(.0,5.14,z+.85),Vector3(2.4,0,.19),Vector3(.0,2.4,.15),.98)
	for i: int in range(18):
		var from_x := lerpf(-7.3, 7.3, i / 18.0)
		var to_x := lerpf(-7.3, 7.3, (i+1) / 18.0)
		var a := Vector3(from_x, 5.84 + 2.46 * (1.0 - absf(from_x) / 7.3), z + .77)
		var b := Vector3(to_x, 5.84 + 2.46 * (1.0 - absf(to_x) / 7.3), z + .77)
		_beam(_detail, a, b, .34, Color("#5b5265"))
		_beam(_detail, a + Vector3.DOWN * .3, b + Vector3.DOWN * .3, .11, Color("#392e46"))
	for side: int in [-1, 1]:
		var center := side * WINDOW_ORIGIN.x
		_box(Vector3(side * 9.18, 4.34, z), Vector3(5.78, 6.25, .64), _stone, false)
		_arch_window(center, WINDOW_ORIGIN.y, side == -1)
		_pillar(Vector3(side * 2.26, 0, z + .50), .55, 7.8)
		_pillar(Vector3(side * 6.38, 0, z + .53), .57, 8.05)
		var beam := SurfaceTool.new()
		beam.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(2):
			var start := Vector3(center + (i - .5) * 1.62, 4.57 - i * .97, WINDOW_ORIGIN.y + .08)
			var end := start + MOON_RAY * ((.08 - start.y) / MOON_RAY.y)
			var edge := Vector3.RIGHT * .79
			_quad(beam, [start - edge, start + edge, end + edge, end - edge])
		_mesh(beam.commit(), _ray, false)


func _arch_height(x: float) -> float:
	var a := clampf(absf(x) / 1.94, 0.0, 1.0)
	return 4.91 + 2.06 * (1.0 - pow(a, 1.36))


func _arch_window(center: float, z: float, has_moon: bool) -> void:
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	glass.set_shader_parameter("moon_side", 1.0 if has_moon else 0.0)
	_glass.append(glass)
	var panes := SurfaceTool.new()
	panes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment: int in range(16):
		var x := lerpf(-1.94, 1.94, segment / 16.0)
		var next := lerpf(-1.94, 1.94, (segment + 1) / 16.0)
		var a := Vector3(center + x, _arch_height(x), z)
		var b := Vector3(center + next, _arch_height(next), z)
		_quad(panes, [a, b, Vector3(b.x, 1.24, z), Vector3(a.x, 1.24, z)],
			Vector2((x+1.94)/3.88, 1.0-a.y/7.0), Vector2((next+1.94)/3.88, 1.0-b.y/7.0),
			Vector2((next+1.94)/3.88, .83), Vector2((x+1.94)/3.88, .83))
		_quad(wall, [Vector3(a.x, 7.52, z), Vector3(b.x, 7.52, z), b, a])
		_beam(_detail, a + Vector3.BACK * .09, b + Vector3.BACK * .09, .27, Color("#50465c"))
	_mesh(panes.commit(), glass, false)
	_mesh(wall.commit(), _stone, false)
	for side: int in [-1, 1]:
		_block(Vector3(center + side * 1.94, 3.02, z + .11), Vector3(.26, 3.63, .28), Color("#585066"))
	_block(Vector3(center, 1.24, z + .21), Vector3(4.19, .23, .48), Color("#5d5268"))
	_block(Vector3(center, 3.49, z + .08), Vector3(.10, 4.57, .15), Color("#2a2a3c"))
	_block(Vector3(center, 3.62, z + .10), Vector3(3.71, .10, .16), Color("#373046"))
	_beam(_detail, Vector3(center - 1.45, 2.35, z + .15), Vector3(center + 1.05, 2.18, z + .15), .22, Color("#3d2c37"))
	_beam(_detail, Vector3(center + .77, 3.38, z + .16), Vector3(center + 1.69, 4.61, z + .16), .17, Color("#44353e"))


func _build_side(side: int) -> void:
	var offset := Vector3.RIGHT * side * SIDE_ROW_OFFSET
	_box(Vector3(side * 8.7, 4.72, -1.6) + offset, Vector3(.42, 9.5, 18.9), _stone, false)
	for row: int in range(5):
		var z := -7.62 + row * 3.54
		_bookcase(side, z)
		_pillar(Vector3(side * 7.25, 0, z - 1.57) + offset, .40, 7.3)
		if row == 1 or row == 3:
			var cloth := ShaderMaterial.new()
			cloth.shader = BANNER
			var quad := QuadMesh.new()
			quad.size = Vector2(.99, 2.64)
			var banner := _mesh(quad, cloth, false)
			banner.position = Vector3(side * 7.16, 5.25, z - 1.51) + offset
			banner.rotation.y = -side * .74
			_beam(_detail, banner.position + Vector3(-.57, 1.32, .0), banner.position + Vector3(.57, 1.32, .0), .07, _gold)
		for j: int in range(4):
			var at := Vector3(side * _random.randf_range(6.43, 7.45), .07, z + _random.randf_range(-1.57, 1.69))
			_book(at + offset, _random.randf_range(.33,.63), _random.randf_range(-1.2,1.2))
	_web(Vector3(side * 7.10, 4.82, -4.25) + offset, Vector3(0, 0, 1.65), Vector3(0, 1.58, 0), .68)
	_web(Vector3(side * 7.02, 3.28, 2.65) + offset, Vector3(0, 0, 1.36), Vector3(0, 1.43, 0), .57)
	_web(Vector3(side * 6.62, 1.83, 7.21) + offset, Vector3(1.13, 0, .12), Vector3(0, 1.60, -.38), .44)
	_web(Vector3(side * 5.46, 5.74, -9.05), Vector3(1.37, 0, 0), Vector3(0, 1.17, 0), .49)
	_ladder(side, -5.3 if side == -1 else .28)


func _bookcase(side: int, z: float) -> void:
	var x := side * (7.95 + SIDE_ROW_OFFSET)
	_block(Vector3(x, 2.78, z), Vector3(.73, 5.58, 3.03), Color("#36252d"))
	for end: float in [-1.46, 1.46]:
		_block(Vector3(x - side * .06, 2.81, z + end), Vector3(.93, 5.65, .15), Color("#65453b"))
	for level: int in range(7):
		var y := .26 + level * .78
		_block(Vector3(x - side * .08, y, z), Vector3(BOOKCASE_DEPTH, .15, 2.94), Color("#694b45"))
		_block(Vector3(x - side * .52, y + .05, z), Vector3(.065, .038, 2.95), Color("#9b6350"))
		if level == 6:
			continue
		var place := z - 1.34
		while place < z + 1.23:
			var width := _random.randf_range(.105,.205)
			var height := _random.randf_range(.31,.61)
			var tint := Color(BOOKS[_random.randi_range(0, BOOKS.size() - 1)]).lightened(_random.randf_range(.02,.16))
			if _random.randf() > .11:
				var at := Vector3(x - side * _random.randf_range(.40,.49), y + .07 + height * .5, place)
				_block(at, Vector3(.25, height, width), tint, Vector3(_random.randf_range(-.36,.32),0,0))
				if _random.randf() < .56:
					_block(at + Vector3(-side * .127, height * .23, 0), Vector3(.014,.038,width * .78), tint.lerp(_gold,.53))
			place += width + _random.randf_range(.019,.065)


func _pillar(base: Vector3, width: float, height: float) -> void:
	_box(base + Vector3.UP * height * .5, Vector3(width, height, width), _stone)
	for y: float in [.15, .41, height - .35, height - .14]:
		_block(base + Vector3.UP * y, Vector3(width + .21,.19,width + .21), Color("#5e5263"))
	for level: int in range(2, 13):
		var foot := base + Vector3(0, level * height / 15.0, width * .50)
		_block(foot, Vector3(width*.98,.032,.031), Color("#2d263c"))


func _ladder(side: int, z: float) -> void:
	var first := Vector3(side * (6.76 + SIDE_ROW_OFFSET), .13, z)
	var last := Vector3(side * (7.47 + SIDE_ROW_OFFSET), 3.94, z + .43)
	for rail: float in [-.25,.25]:
		var offset := Vector3(0,0,rail)
		_beam(_detail, first + offset,last + offset,.076,Color("#715246"))
	for rung: int in range(9):
		var at := first.lerp(last, (rung+.65)/9.6)
		_beam(_detail, at + Vector3(0,0,-.25),at + Vector3(0,0,.25),.056,Color("#927060"))


func _build_foreground() -> void:
	for side: int in [-1,1]:
		var at := Vector3(side * 5.69, .99, 7.76)
		_block(at, Vector3(2.56,.19,1.59), Color("#52332f"))
		_block(at + Vector3(0,.088,0), Vector3(2.61,.069,1.63), Color("#7d5140"))
		for dx: float in [-.83,.83]:
			for dz: float in [-.44,.44]:
				_block(at + Vector3(dx,-.43,dz), Vector3(.19,.89,.19), Color("#49313b"))
		for stack in 8:
			var book := at + Vector3(side * (.68 + .053*sin(stack*1.76)), .19 + stack * .12, -.07)
			_book(book, .94+.13*sin(stack*.73), side*.16 + sin(stack*1.63)*.33)
		_block(at + Vector3(0,-.045,.797),Vector3(2.56,.036,.034),_gold)
		if side < 0:
			_candle(at+Vector3(-.44,1.10,-.1),.31)
		_scattered_volumes(side)
		_web(Vector3(side*7.05,3.91,-8.83),Vector3(1.94,0,.51),Vector3(0,1.82,0),.94)
		for i: int in range(2 if side < 0 else 1):
			_candle(at + Vector3(-side * (.58-i*.16),.14,.29+i*.09), .54 + .25 * i)
		# Fragments of the reading gallery frame the front corners.
		for j in range(7):
			_book(Vector3(side*(7.27+.092*cos(j)),.16+.125*j,6.51),1.08,-side*.29+.08*j)
	_armillary(Vector3(-5.31, 1.19, 7.51))
	_potion(Vector3(5.20, 1.16, 7.53))


func _scattered_volumes(side: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7953 + side
	var z := -3.2 if side < 0 else -.8
	var end := Vector3(side*8.04,.16,z)
	_block(end, Vector3(.49,.12,2.43), Color("#483430"), Vector3(-.105,side*.37,0))
	_block(end+Vector3(side*.07,.45,.26),Vector3(.32,.09,2.61),Color("#584136"),Vector3(.42,-side*.41,.16))
	for j in 15:
		var at := Vector3(side*rng.randf_range(7.21,8.85),.072,z+rng.randf_range(-2.2,2.41))
		var turn := rng.randf_range(-1.12,1.24)
		_book(at, rng.randf_range(.43,.88),turn)
		if j%5==1:
			_book(at+Vector3.UP*.13,.57,turn+.48)
	for j in 13:
		var loose := Vector3(side*rng.randf_range(7.10,8.47),.019+.003*j,rng.randf_range(-5.21,3.8))
		var angle := rng.randf_range(-2.1,2.1)
		var rot := Basis(Vector3.UP,angle)
		_add(_detail,loose,Vector3(.31,.011,.44),rot,Color("#a89779"))
		_add(_detail,loose+rot*Vector3(0,.026,-.255),Vector3(.31,.012,.09),rot*Basis(Vector3.RIGHT,.58),Color("#c1ab84"))
		for i in 4:
			_add(_detail,loose+rot*Vector3(-.013,.007,-.11+.04*i),Vector3(.185,.004,.015),rot,Color("#51404c"))
	# Fine, uneven strands hanging between shelves.
	for j in 11:
		var start := Vector3(side*9.48,rng.randf_range(3.43,5.51),-7.4+j*1.14)
		var end_tip := start+Vector3(-side*rng.randf_range(.27,.97),rng.randf_range(-2.14,-.94),.36)
		var bend := start.lerp(end_tip,.54)+Vector3(-side*.076,-.26,.17)
		_beam(_silk,start,bend,.011,Color("#887598"))
		_beam(_silk,bend,end_tip,.009,Color("#776084"))
		if j%3==0:
			_beam(_silk,bend,bend+Vector3(-side*.1,-.64,.027),.013,Color("#9583ac"))


func _candle(at: Vector3, height: float) -> void:
	_block(at + Vector3.UP * height*.5, Vector3(.125,height,.126),Color("#be935d"))
	_block(at + Vector3(.037,height*.58,.039), Vector3(.027,height*.66,.028),Color("#d0a971"))
	_add(_flames, at + Vector3.UP*(height+.082), Vector3(.085,.253,.086), Basis(Vector3.BACK, -.17), Color.WHITE)


func _book(at: Vector3, size: float, turn: float) -> void:
	var rotation := Basis(Vector3.UP, turn)
	var tint := Color(BOOKS[_random.randi_range(0, BOOKS.size() - 1)]).lightened(.20)
	_add(_detail, at, Vector3(size,.091,size*.68), rotation, Color("#9c806d"))
	for side: float in [-1.0,1.0]:
		_add(_detail, at + Vector3.UP*side*.051, Vector3(size*1.07,.021,size*.72), rotation, tint)
	_add(_detail, at + rotation * Vector3(-size*.47,0,0), Vector3(.064,.12,size*.72), rotation, tint)


func _potion(at: Vector3) -> void:
	var violet := StandardMaterial3D.new()
	violet.albedo_color = Color("#a338bb")
	violet.roughness = .18
	violet.metallic = .41
	violet.emission_enabled = true
	violet.emission = Color("#491356")
	violet.emission_energy_multiplier = .52
	var orb := SphereMesh.new()
	orb.radius = .17
	orb.height = .35
	orb.radial_segments = 12
	orb.rings = 7
	var glass := _mesh(orb, violet)
	glass.position = at + Vector3.UP*.13
	_box(at + Vector3.UP*.32,Vector3(.106,.195,.105), violet)
	_block(at + Vector3.UP*.43,Vector3(.14,.07,.14),Color("#be8a58"))


func _armillary(at: Vector3) -> void:
	_block(at, Vector3(.33,.22,.33), _gold)
	_beam(_detail, at, at+Vector3.UP*.48, .09, _gold)
	var center := at + Vector3.UP*.44
	for turn: float in [0.0, .68, 1.55]:
		var normal := Vector3(0, sin(turn), cos(turn))
		var axis := normal.cross(Vector3.RIGHT)
		for i: int in range(24):
			var a := TAU*i/24.0
			var b := TAU*(i+1)/24.0
			_beam(_detail, center + .40 * (Vector3.RIGHT*cos(a)+axis*sin(a)),
				center + .40 * (Vector3.RIGHT*cos(b)+axis*sin(b)), .029, _gold)


func _build_seal() -> void:
	var center := Vector3(0,.016,-3.46)
	for radius: float in [2.78, 3.01]:
		for i: int in range(72):
			var a := i*TAU/72.0
			var b := (i+1)*TAU/72.0
			_beam(_silk, center + Vector3(cos(a),0,sin(a))*radius,
				center + Vector3(cos(b),0,sin(b))*radius,.018,Color("#463177"))
	for i: int in range(22):
		var angle := i*TAU/22.0
		var axis := Vector3(cos(angle),0,sin(angle))
		_beam(_silk,center+axis*2.83,center+axis*2.94,.027,Color("#635094"))


func _web(center: Vector3, horizontal: Vector3, vertical: Vector3, brightness: float) -> void:
	var tips := PackedVector3Array()
	var tint := Color("#906dbc").darkened(1.0 - brightness)
	for i: int in range(9):
		var angle := TAU * (i + _random.randf_range(-.19,.19)) / 9.0
		var tip := center + (horizontal * cos(angle) + vertical * sin(angle)) * _random.randf_range(.67,1.10)
		tips.append(tip)
		_beam(_silk, center, tip, .018, tint)
	for row: int in range(1,5):
		for i: int in range(9):
			if _random.randf() < .26:
				continue
			var a := center.lerp(tips[i], row * .205 + _random.randf_range(-.048,.038))
			var b := center.lerp(tips[(i+1)%9], row * .205 + _random.randf_range(-.034,.044))
			var sag := a.lerp(b, .52).lerp(center,.10) + Vector3.DOWN * .035
			_beam(_silk, a, sag, .012, tint)
			_beam(_silk, sag, b, .012, tint)


func _quad(tool: SurfaceTool, points: Array[Vector3], a := Vector2.ZERO, b := Vector2.RIGHT,
		c := Vector2.ONE, d := Vector2.DOWN) -> void:
	var uvs := [a,b,c,d]
	for i: int in [0,1,2,0,2,3]:
		tool.set_uv(uvs[i])
		tool.set_normal(Vector3.BACK)
		tool.add_vertex(points[i])


func _block(at: Vector3, size: Vector3, color: Color, angles := Vector3.ZERO) -> void:
	_add(_detail, at, size, Basis.from_euler(angles), color)


func _beam(items: Array[Dictionary], from: Vector3, to: Vector3, width: float, tint: Color) -> void:
	var axis := from.direction_to(to)
	var across := axis.cross(Vector3.BACK if absf(axis.z) < .93 else Vector3.RIGHT).normalized()
	_add(items, (from+to)*.5, Vector3(width,from.distance_to(to),width), Basis(across, axis, across.cross(axis)), tint)


func _add(items: Array[Dictionary], at: Vector3, size: Vector3, basis: Basis, tint: Color) -> void:
	items.append({"transform": Transform3D(basis.scaled_local(size),at), "color": tint})


func _batch(items: Array[Dictionary], silk: bool, material: Material = null) -> void:
	if material == null:
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.roughness = .72 if silk else .85
		if silk:
			plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material = plain
	var batch := MultiMesh.new()
	batch.mesh = BoxMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.instance_count = items.size()
	for i: int in items.size():
		batch.set_instance_transform(i,items[i]["transform"])
		batch.set_instance_color(i,items[i]["color"])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)


func _box(at: Vector3, size: Vector3, material: Material, shadows := true) -> void:
	var box := BoxMesh.new()
	box.size = size
	_mesh(box, material, shadows).position = at


func _mesh(mesh: Mesh, material: Material, shadows := true) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
