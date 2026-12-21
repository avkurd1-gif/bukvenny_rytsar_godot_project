extends "res://scripts/experiments/library_diorama/library_hall.gd"

const BOOK_AURA := preload("res://scripts/experiments/library_diorama/putanik_book_aura.gdshader")
const FLAME := preload("res://scripts/experiments/library_diorama/alchemy_flame.gdshader")
const GLASSWARE := preload("res://scripts/experiments/library_diorama/alchemy_glass.gdshader")
const INK := preload("res://scripts/experiments/library_diorama/alchemy_ink.gdshader")
const BOOK := Vector3(0, 3.24, -7.76)
const TANK := Vector3(-6.51, 0, -5.92)
const ARCH_STONE := Color("#555063")
const BRASS := Color("#ae7a42")
const ROOM_HEIGHT := 25.2
const ROOM_DEPTH := 55.0
const ROOM_NEAR := 36.0
const ROOM_SIDE := 12.22
const TORCHES := [Vector3(-8.06, 2.49, 1.22), Vector3(8.06, 2.49, 1.22),
	Vector3(-4.45, 2.67, -8.67), Vector3(4.45, 2.67, -8.67)]

var _book_light: OmniLight3D
var _tank_light: OmniLight3D
var _aura: ShaderMaterial
var _torch_fire: Array[ShaderMaterial] = []
var _glassware := ShaderMaterial.new()
var _liquid := ShaderMaterial.new()
var _specimen_ink := ShaderMaterial.new()
var _bronze := StandardMaterial3D.new()
var _iron := StandardMaterial3D.new()
var _specimen := Node3D.new()
var _bubbles: Array[MeshInstance3D] = []
var _vapour := ShaderMaterial.new()
var _lamps: Array[OmniLight3D] = []
var _ritual_strength := 1.0
var _bubbles_visible := true


func _ready() -> void:
	_glassware.shader = GLASSWARE
	_liquid.shader = INK
	_specimen_ink.shader = INK
	_specimen_ink.set_shader_parameter("specimen", true)
	_bronze.albedo_color = Color("#b18a57")
	_bronze.metallic = .74
	_bronze.roughness = .23
	_iron.albedo_color = Color("#47394a")
	_iron.metallic = .64
	_iron.roughness = .57
	super._ready()
	for material: ShaderMaterial in [floor_material, _stone, _props]:
		material.set_shader_parameter("laboratory", true)
	floor_material.set_shader_parameter("ritual_book", BOOK)


func _build_lights() -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#090913")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#aaa5cb")
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	for point: Vector3 in TORCHES:
		_lamps.append(_light(point+Vector3(-signf(point.x)*.15,.22,.21),Color("#cc61ff"),3.65))
	for side in [-1,1]:
		_lamps.append(_light(Vector3(side*5.84,1.72,7.09),Color("#ac61ed"),2.84))
	ink = _light(Vector3.ZERO, Color("#c54dff"), 7.4)
	_book_light = _light(BOOK + Vector3(.04, .30, .68), Color("#b074ff"), 4.65)
	_tank_light = _light(TANK + Vector3(.78, 1.41, -.18), Color("#d54aff"), 4.13)


func configure(values: Dictionary) -> void:
	_ritual_strength = float(values["cold"]) * .01
	for lamp in _lamps:
		lamp.light_energy = _ritual_strength * (1.17 if lamp.position.z > 3. else 2.48)
	_vapour.set_shader_parameter("strength", clampf(float(values["fog"])*.0085,0.,.6))
	var detail := int(values["quality"])
	_bubbles_visible = detail > 0
	_glassware.set_shader_parameter("intensity", 1.14 if detail == 0 else 1.38)
	environment.ambient_light_energy = .39 + _ritual_strength * .145
	for material: ShaderMaterial in [floor_material, _stone, _props]:
		material.set_shader_parameter("moonlight", 0.0)
		material.set_shader_parameter("ritual_light", _ritual_strength)
	floor_material.set_shader_parameter("shadow_quality", int(values["shadows"]))
	for bubble: MeshInstance3D in _bubbles:
		bubble.visible = _bubbles_visible


func animate_ritual(clock: float, staff: Vector3, strength: float, release: float) -> void:
	ink.position = staff
	ink.light_energy = strength * (3.28 + release * .75)
	_book_light.light_energy = _ritual_strength * 2.30
	_tank_light.light_energy = _ritual_strength * 2.62
	_aura.set_shader_parameter("strength", _ritual_strength * 1.04)
	_liquid.set_shader_parameter("glow", _ritual_strength * 1.49)
	_specimen_ink.set_shader_parameter("glow", _ritual_strength)
	floor_material.set_shader_parameter("ink_position", staff)
	floor_material.set_shader_parameter("ink_light", strength)
	for i: int in _torch_fire.size():
		_torch_fire[i].set_shader_parameter("intensity", _ritual_strength * (1.63 + .079 * sin(clock * 8.2 + i * 1.7)))
	_specimen.rotation.y = .33 + sin(clock * .42) * .28
	_specimen.position.y = .94 + sin(clock * .94) * .10
	if _bubbles_visible:
		for i: int in _bubbles.size():
			var h := fposmod(clock * .37 + i * .29, 1.54)
			var direction := Vector2.from_angle(i * 2.37 + clock * .25)
			_bubbles[i].position = TANK + Vector3(direction.x * .56, .86 + h, direction.y * .56)


func _build_back_wall() -> void:
	var middle := ROOM_NEAR - ROOM_DEPTH * .5
	var width := ROOM_SIDE * 2.0 + 1.0
	_shell_box(Vector3(0, ROOM_HEIGHT * .5, ROOM_NEAR - ROOM_DEPTH), Vector3(width, ROOM_HEIGHT, .76))
	_shell_box(Vector3(0, ROOM_HEIGHT * .5, ROOM_NEAR), Vector3(width, ROOM_HEIGHT, .76))
	_shell_box(Vector3(0, ROOM_HEIGHT, middle), Vector3(width, .62, ROOM_DEPTH + 1.0))
	_shell_box(Vector3(0, -.30, middle), Vector3(width, .48, ROOM_DEPTH + 1.0))
	_box(Vector3(0, .51, -10.70), Vector3(13.45, 1.02, 2.20), _stone, false)
	_arch(0.0, 4.24, -9.43, 3.08, 2.68, .68)
	_arch(0.0, 3.77, -9.82, 3.10, 2.38, .32)
	for side: int in [-1, 1]:
		_arch(side * 7.36, 1.98, -8.98, 2.88, 1.97, .44)
		_hanging_banner(Vector3(side * 2.91, 3.32, -10.50), Vector2(1.40, 2.73), 0.0)
		_bookcase(side, -6.80)
		_add_rubble(Vector3(side * 5.74, .05, -6.27))
	_build_lectern()
	_build_vault()


func _build_vault() -> void:
	# Solid masonry in the spandrels, with open sight lines into all three aisles.
	var wall := SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec: Vector4 in [Vector4(0,4.24,3.08,2.68),Vector4(-7.36,1.98,2.88,1.97),Vector4(7.36,1.98,2.88,1.97)]:
		for i in 22:
			var a := _arch_point(spec.x,spec.y,-9.98,spec.z,spec.w,(i+1.)/22.)
			var b := _arch_point(spec.x,spec.y,-9.98,spec.z,spec.w,i/22.)
			_quad(wall,[Vector3(a.x,18.,a.z),Vector3(b.x,18.,b.z),b,a])
	_mesh(wall.commit(),_stone,false)
	for s: float in [-1.,1.]:
		_box(Vector3(s*4.81,9.,-10.35),Vector3(1.15,18.,.72),_stone,false)
		_box(Vector3(s*11.,9.,-10.35),Vector3(3.34,18.,.72),_stone,false)
		_box(Vector3(s*4.81,10.75,-9.91),Vector3(.66,14.,.75),_stone,false)
		_block(Vector3(s*4.81,6.12,-9.9),Vector3(1.05,.26,1.),ARCH_STONE)
	_block(Vector3(0,6.47,-9.89),Vector3(24.,.22,.55),ARCH_STONE)
	# Continue the vista past the book. Deep recesses stay dark behind both wings.
	_arch(0.,3.46,-13.44,2.96,2.04,.42)
	_arch(0.,2.85,-16.77,2.85,1.71,.31)
	_box(Vector3(0,.45,-14.91),Vector3(10.,1.08,6.5),_stone,false)
	for s: float in [-1.,1.]:
		_arch(s*7.35,1.52,-12.52,2.59,1.62,.35)
		_box(Vector3(s*9.67,3.8,-13.65),Vector3(1.05,7.6,9.3),_stone,false)
		_box(Vector3(s*5.37,3.8,-14.12),Vector3(1.02,7.6,7.6),_stone,false)
		for j in 4:
			_block(Vector3(s*7.35,-.10+j*.115,-10.54-j*.44),Vector3(3.27,.22,.52),ARCH_STONE.darkened(.41))
		# Broken stone courses catch grazing light on the sides of each buttress.
		for support: Vector3 in [Vector3(s*4.29,0,-9.43), Vector3(s*9.09,0,.77),Vector3(s*9.09,0,-5.62)]:
			var width := .98 if support.z < -8. else 1.22
			for i in (6 if support.z < -8. else 11):
				var mid := support+Vector3(0,.92+i*.364,0)
				var tint := Color("#37354d").lightened(.061*absf(sin(i*3.47+support.x)))
				_block(mid,Vector3(width+.06+.064*cos(i*2.46),.328,1.12+.053*sin(i*1.77)),tint)
			for h in [.66,.77,2.83]:
				_block(support+Vector3.UP*h,Vector3(width+.31,.086,1.33),Color("#52495d"))
		# Near masonry is outside the playable footprint.
		for j in 7:
			_block(Vector3(s*8.15,.22+j*.417,7.28),Vector3(1.51-j*.043,.406,1.7-j*.055),Color("#37334b"))
		_block(Vector3(s*8.15,3.02,7.28),Vector3(1.64,.25,1.9),ARCH_STONE)
	_vapour.shader = preload("res://scripts/experiments/klyaksa_diorama/air_ribbon.gdshader")
	_vapour.set_shader_parameter("tint",Color("#995ace"))
	_vapour.set_shader_parameter("wind",.102)
	for strip in [Vector4(-4.81,1.09,-7.51,7.46), Vector4(3.91,.73,-6.23,6.18),
			Vector4(-1.,1.57,-9.92,9.16),Vector4(-7.46,.63,-2.14,4.76),Vector4(7.9,.45,-2.94,4.36)]:
		var quad := QuadMesh.new()
		quad.size=Vector2(strip.w,1.78)
		_mesh(quad,_vapour,false).position=Vector3(strip.x,strip.y,strip.z)


func _arch(x: float, radius: float, z: float, spring: float, rise: float, width: float) -> void:
	for segment: int in range(22):
		var a := _arch_point(x, radius, z, spring, rise, segment / 22.0)
		var b := _arch_point(x, radius, z, spring, rise, (segment + 1) / 22.0)
		var angle := atan2(b.y - a.y, b.x - a.x)
		_block(a.lerp(b, .5), Vector3(a.distance_to(b) * 1.01, width, .86),
			ARCH_STONE.lightened(_random.randf_range(-.10, .15)), Vector3(0, 0, angle))
	for side: int in [-1, 1]:
		_buttress(Vector3(x + side * radius, 0.0, z), width, spring + .05)


func _arch_point(x: float, radius: float, z: float, spring: float, rise: float, t: float) -> Vector3:
	var angle := t * PI
	return Vector3(x + cos(angle) * radius, spring + sin(angle) * rise, z)


func _buttress(base: Vector3, width: float, height: float) -> void:
	_box(base + Vector3.UP * height * .5, Vector3(width + .30, height, 1.08), _stone, false)
	for i: int in range(3):
		_block(base + Vector3.UP * (.13 + .22 * i),
			Vector3(width + .86 - i * .14, .26, 1.60 - i * .15), ARCH_STONE.darkened(.07 * i))
	_block(base + Vector3.UP * (height - .12), Vector3(width + .58, .25, 1.28), ARCH_STONE)


func _hanging_banner(at: Vector3, size: Vector2, yaw: float) -> void:
	var cloth := ShaderMaterial.new()
	cloth.shader = BANNER
	var flag := QuadMesh.new()
	flag.size = size
	var banner := _mesh(flag, cloth, false)
	banner.position = at
	banner.rotation.y = yaw
	var axis := banner.basis.x * (size.x * .57)
	var rod := at + Vector3.UP * (size.y * .5 + .025)
	_beam(_detail, rod - axis, rod + axis, .077, BRASS)


func _build_side(side: int) -> void:
	_shell_box(Vector3(side * ROOM_SIDE, ROOM_HEIGHT * .5, ROOM_NEAR - ROOM_DEPTH * .5),
		Vector3(.81, ROOM_HEIGHT, ROOM_DEPTH + .80))
	for z: float in [-5.62, .77, 6.85]:
		var base := Vector3(side * 9.09, 0, z)
		_buttress(base, .91, 5.1)
		_beam(_detail, base + Vector3.UP * 5.0, Vector3(side * ROOM_SIDE, 6.61, z), .54, ARCH_STONE)
	_bookcase(side, -3.32)
	_hanging_banner(Vector3(side * 9.74, 3.02, -3.40), Vector2(1.63, 2.91), side * -.92)
	_add_rubble(Vector3(side * 8.69, .06, 1.31))


func _shell_box(at: Vector3, dimensions: Vector3) -> void:
	var block := BoxMesh.new()
	block.size = dimensions
	var face := _mesh(block, _stone, false)
	face.position = at
	face.add_to_group("putanik_laboratory_shell")


func _build_lectern() -> void:
	for step: int in range(4):
		var h := .255 * (step + 1)
		var width := 10.06 - step * .39
		var face := -5.73 - step * .49
		var depth := absf(-9.68 - face)
		_box(Vector3(0, h - .1275, face - depth * .5), Vector3(width, .255, depth), _stone, false)
		_block(Vector3(0, h - .039, face + .028), Vector3(width + .05, .084, .118), ARCH_STONE)
	_block(Vector3(0, 1.18, BOOK.z), Vector3(1.70, .31, 1.36), Color("#32242e"))
	_block(Vector3(0, 2.01, BOOK.z), Vector3(.94, 1.42, .83), Color("#4d383d"))
	_block(Vector3(0, 2.76, BOOK.z), Vector3(1.77, .31, 1.27), Color("#3d2633"))
	_block(Vector3(0, 2.91, BOOK.z), Vector3(1.89, .14, 1.29), BRASS)
	for side: float in [-1.0, 1.0]:
		_open_page(side)
	var aura := QuadMesh.new()
	aura.size = Vector2(1.96, 2.52)
	_aura = ShaderMaterial.new()
	_aura.shader = BOOK_AURA
	_mesh(aura, _aura, false).position = BOOK + Vector3.UP * 1.18


func _open_page(side: float) -> void:
	var pages := StandardMaterial3D.new()
	pages.albedo_color = Color("#d8bd9d")
	pages.emission_enabled = true
	pages.emission = Color("#c79ce1")
	pages.emission_energy_multiplier = .27
	pages.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hinge := BOOK + Vector3.DOWN * .12
	var near := hinge + Vector3(0, -.16, .43)
	var far := hinge + Vector3(0, .21, -.47)
	var leaf := Vector3(side * .87, .08, -.025)
	var paper := SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(paper, [near, far, far + leaf, near + leaf])
	_mesh(paper.commit(), pages, false)
	_beam(_detail, near + Vector3.DOWN * .048, near + leaf + Vector3.DOWN * .048, .062, Color("#77563d"))
	_beam(_detail, near + leaf, far + leaf, .041, Color("#755862"))
	for line: int in range(6):
		var start := near.lerp(far, .14 + line * .12) + Vector3.UP * .018
		_beam(_detail, start + leaf * .19, start + leaf * (.79 - .14 * (line % 3)), .019, Color("#4c2b54"))


func _build_foreground() -> void:
	for point: Vector3 in TORCHES:
		_wall_torch(point)
	_build_tank()
	var left := Vector3(-8.22, 0, -2.32)
	_workbench(left, Vector2(1.24, 2.68))
	_flask(left + Vector3(.13, 1.14, -.74), .75)
	_flask(left + Vector3(-.26, 1.14, .33), .57)
	var right := Vector3(8.42, 0, -3.56)
	_workbench(right, Vector2(1.36, 2.98))
	_flask(right + Vector3(-.28, 1.14, -.11), 1.31)
	_flask(right + Vector3(.29, 1.14, .76), .49)
	_retort(right + Vector3(.08, 1.25, -.94))
	var study := Vector3(8.15, 0, -6.30)
	_workbench(study, Vector2(1.67, 1.72))
	_armillary(study + Vector3(-.15, 1.23, .06))
	for side: int in [-1, 1]:
		var close := Vector3(side * 5.84, 0, 7.10)
		_workbench(close, Vector2(2.67, 1.84))
		_flask(close + Vector3(-side * .35, 1.14, -.21), 1.94 if side==1 else 1.54)
		_retort(close + Vector3(-side * .89, 1.14, .50))
		for i in 6:
			_book(close + Vector3(side * (.69 + .06 * sin(i*1.23)), 1.21 + .12 * i, .14), .98, -.34 * side + i * .13)
		_flask(close + Vector3(side * .68, 1.88, .14),.76)
		# A brass distillation coil to the side of the main flask.
		var socket := close + Vector3(side*.54, 1.14, -.65)
		_cylinder(socket+Vector3.UP*.79,.04,.055,1.58,_bronze)
		var prev := socket + Vector3(.21,.56,0)
		for k in range(1,33):
			var next := socket+Vector3(.21*cos(k*.59),.56+.032*k,.21*sin(k*.59))
			_metal_link(prev,next,.022,_bronze)
			prev = next


func _wall_torch(at: Vector3) -> void:
	var rear := at.z < -8.0
	var wall := Vector3(0, 0, -.39) if rear else Vector3(signf(at.x) * .70, 0, -.29)
	var cup := at + Vector3.DOWN * .39
	_cylinder(cup + wall * .92 + Vector3.DOWN * .17, .15, .16, .51, _iron)
	_metal_link(cup + Vector3.DOWN * .28, cup + wall + Vector3.DOWN * .45, .053, _bronze)
	_cylinder(cup, .20, .09, .16, _iron)
	_cylinder(cup + Vector3.UP * .085, .216, .216, .051, _bronze)
	var flame := ShaderMaterial.new()
	flame.shader = FLAME
	_torch_fire.append(flame)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.31, 1.90)
	var visual := _mesh(quad, flame, false)
	visual.position = at + Vector3.UP * .24
	visual.rotation.y = 0.0 if rear else -signf(at.x) * .24


func _build_tank() -> void:
	_cylinder(TANK + Vector3.UP * .19, 1.16, 1.28, .38, _iron)
	_cylinder(TANK + Vector3.UP * .44, 1.11, 1.13, .45, _iron)
	_cylinder(TANK + Vector3.UP * .70, 1.12, 1.12, .13, _bronze)
	_cylinder(TANK + Vector3.UP * 1.87, .98, .98, 2.38, _glassware, false, 40)
	_cylinder(TANK + Vector3.UP * 1.02, .91, .94, .66, _liquid, true, 32)
	_cylinder(TANK + Vector3.UP * 3.08, 1.08, 1.12, .19, _bronze)
	_cylinder(TANK + Vector3.UP * 3.25, .79, 1.09, .26, _iron)
	_cylinder(TANK + Vector3.UP * 3.41, .47, .81, .10, _bronze)
	_cylinder(TANK + Vector3.UP * 3.53, .34, .41, .17, _iron)
	_cylinder(TANK + Vector3.UP * 3.63, .37, .37, .075, _bronze)
	for i: int in range(16):
		var axis := Vector2.from_angle(i * TAU / 16.0)
		for y: float in [.40, 3.09]:
			_orb(TANK + Vector3(axis.x * 1.095, y, axis.y * 1.095), Vector3.ONE * .061, _bronze)
	for i: int in range(4):
		var axis := Vector2.from_angle(.52 + i * TAU / 4.0)
		var column := TANK + Vector3(axis.x * 1.015, 0, axis.y * 1.015)
		_metal_link(column + Vector3.UP * .70, column + Vector3.UP * 3.02, .036, _bronze)
	_specimen.position = TANK + Vector3.UP * .94
	add_child(_specimen)
	for i: int in range(13):
		var t := i / 12.0
		var center := Vector3(sin(t * 7.4) * .33, .01 + 1.49 * t, cos(t * 5.2) * .14)
		var radius := lerpf(.42, .094, t) + sin(i * 2.6) * .065
		_orb(center, Vector3(radius, radius * 1.21, radius * .85), _specimen_ink, _specimen)
		if i % 2 == 0:
			_orb(center + Vector3(cos(i * 2.1) * .38, .02, sin(i * 2.0) * .36),
				Vector3.ONE * radius * .53, _specimen_ink, _specimen)
	for i: int in range(6):
		_bubbles.append(_orb(TANK, Vector3.ONE * (.026 + .008 * (i % 3)), _liquid))
	_tank_ladder(TANK + Vector3(-.72, .07, 1.85))


func _tank_ladder(bottom: Vector3) -> void:
	var top := bottom + Vector3(-.20, 1.88, -.95)
	for offset: float in [-.24, .24]:
		var shift := Vector3(offset, 0, 0)
		_beam(_detail, bottom + shift, top + shift, .081, Color("#78523a"))
	for i: int in range(7):
		var rung := bottom.lerp(top, (i + .56) / 7.7)
		_beam(_detail, rung + Vector3.LEFT * .25, rung + Vector3.RIGHT * .25, .055, BRASS)


func _workbench(at: Vector3, footprint: Vector2) -> void:
	_block(at + Vector3.UP * .96, Vector3(footprint.x, .26, footprint.y), Color("#3e2a2c"))
	for plank: int in range(4):
		var offset := (plank - 1.5) * footprint.x * .244
		_block(at + Vector3(offset, 1.107, 0), Vector3(footprint.x * .238, .062, footprint.y + .06), Color("#624233").lightened(plank * .025))
	for x: float in [-.40, .40]:
		for z: float in [-.39, .39]:
			_block(at + Vector3(x * footprint.x, .46, z * footprint.y), Vector3(.16, .90, .16), Color("#463238"))
	_block(at + Vector3.UP * .26, Vector3(footprint.x * .85, .09, footprint.y * .88), Color("#473034"))
	_book(at + Vector3(.10, 1.19, footprint.y * .39), .40, .40)


func _flask(at: Vector3, size: float) -> void:
	_orb(at + Vector3.UP * size * .37, Vector3(.38, .39, .38) * size, _glassware)
	_orb(at + Vector3.UP * size * .22, Vector3(.303, .20, .303) * size, _liquid)
	_cylinder(at + Vector3.UP * size * .75, .097 * size, .127 * size, .25 * size, _glassware, false, 18)
	_cylinder(at + Vector3.UP * size * .87, .121 * size, .10 * size, .08 * size, _bronze)


func _retort(at: Vector3) -> void:
	var neck := at + Vector3(0, .58, .04)
	var spout := neck + Vector3(-.45, -.12, .14)
	_orb(at + Vector3.UP * .24, Vector3(.25, .26, .25), _glassware)
	_orb(at + Vector3.UP * .15, Vector3(.21, .15, .21), _liquid)
	_metal_link(at + Vector3.UP * .37, neck, .071, _glassware)
	_metal_link(neck, spout, .071, _glassware)
	_metal_link(spout, spout + Vector3(-.07, -.15, 0), .051, _glassware)


func _add_rubble(at: Vector3) -> void:
	for i: int in range(7):
		var size := _random.randf_range(.10, .36)
		var offset := Vector3(_random.randf_range(-.53, .53), size * .23, _random.randf_range(-.67, .67))
		_block(at + offset, Vector3(size, size * .56, size * .81), ARCH_STONE.lightened(_random.randf_range(-.08, .10)),
			Vector3(.10, _random.randf_range(-PI, PI), -.17))


func _cylinder(at: Vector3, top: float, bottom: float, height: float, material: Material,
		caps := true, sides := 20) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	shape.cap_top = caps
	shape.cap_bottom = caps
	var part := _mesh(shape, material, false)
	part.position = at
	return part


func _metal_link(from: Vector3, to: Vector3, radius: float, material: Material) -> void:
	var shaft := _cylinder((from + to) * .5, radius, radius, from.distance_to(to), material, true, 12)
	shaft.quaternion = Quaternion(Vector3.UP, from.direction_to(to))


func _orb(at: Vector3, radii: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 9
	var part := MeshInstance3D.new()
	part.mesh = sphere
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	part.scale = radii
	var container: Node3D = self if parent == null else parent
	container.add_child(part)
	return part


func _build_seal() -> void:
	pass
