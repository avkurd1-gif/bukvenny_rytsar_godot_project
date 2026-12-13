extends Node3D

const WATER := preload("res://scripts/experiments/forest/fountain_water.gdshader")
const SPOUTS := 4
const DROPS_PER_SPOUT := 10
const COLLISION_RADIUS := 1.09

var _drops: MultiMesh
var _water_time := 0.0


func _ready() -> void:
	var limestone := _stone(Color("#88847b"))
	var rim := _stone(Color("#a5a394"))
	var inset := _stone(Color("#65665d"))
	_ring(PackedVector2Array([
		Vector2(1.11, .016), Vector2(1.16, .052), Vector2(1.16, .091),
		Vector2(1.07, .141), Vector2(1.045, .303), Vector2(1.095, .348),
		Vector2(1.095, .414), Vector2(1.046, .452), Vector2(.869, .452),
		Vector2(.831, .397), Vector2(.801, .238), Vector2(.12, .238),
	]), limestone, 12)
	_ring(PackedVector2Array([
		Vector2(1.09, .345), Vector2(1.108, .366), Vector2(1.108, .397),
		Vector2(1.075, .429), Vector2(.856, .449),
	]), rim, 12)
	_ring(PackedVector2Array([
		Vector2(.39, .245), Vector2(.39, .33), Vector2(.32, .38),
		Vector2(.26, .47), Vector2(.205, .60), Vector2(.195, .96),
		Vector2(.275, 1.07), Vector2(.34, 1.13), Vector2(.366, 1.20),
		Vector2(.351, 1.245), Vector2(.275, 1.245), Vector2(.229, 1.20),
		Vector2(.07, 1.20),
	]), rim, 8)
	_ring(PackedVector2Array([
		Vector2(.215, .54), Vector2(.228, .56), Vector2(.216, .63),
		Vector2(.202, .65), Vector2(.198, .83), Vector2(.232, .92),
		Vector2(.222, .98), Vector2(.201, .997),
	]), inset, 8)
	_ring(PackedVector2Array([
		Vector2(.122, 1.194), Vector2(.106, 1.31), Vector2(.154, 1.37),
		Vector2(.158, 1.43), Vector2(.112, 1.483), Vector2(.002, 1.506),
	]), inset, 8)
	_add_water(.846, .378, 12)
	_add_water(.257, 1.221, 12)
	_add_collision()
	_add_streams()


func _process(delta: float) -> void:
	_water_time += delta
	for spout in range(SPOUTS):
		var angle := TAU * spout / SPOUTS + PI / 4.0
		var ray := Vector3(cos(angle), 0, sin(angle))
		for i in range(DROPS_PER_SPOUT):
			var progress := fposmod(_water_time * 1.3 + float(i) / DROPS_PER_SPOUT + spout * .16, 1.0)
			var point := ray * lerpf(.17, .765, progress)
			point.y = lerpf(1.34, .396, progress) + sin(progress * PI) * .68
			var scale := .75 + .25 * cos(i * 2.4 + spout)
			_drops.set_instance_transform(spout * DROPS_PER_SPOUT + i,
				Transform3D(Basis.from_scale(Vector3.ONE * scale), point))


func _ring(profile: PackedVector2Array, material: Material, sides: int) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(material)
	for ring in range(profile.size() - 1):
		var bottom := profile[ring]
		var top := profile[ring + 1]
		var slope := (top - bottom).normalized()
		for segment in range(sides):
			var angle := TAU * segment / sides
			var next := TAU * (segment + 1) / sides
			var side := (angle + next) * .5
			var normal := Vector3(cos(side) * slope.y, -slope.x, sin(side) * slope.y)
			var a := _profile_point(bottom, angle)
			var b := _profile_point(bottom, next)
			var c := _profile_point(top, next)
			var d := _profile_point(top, angle)
			for point: Vector3 in [a, b, c, a, c, d]:
				mesh.set_normal(normal)
				mesh.add_vertex(point)
	_add_mesh(mesh.commit())


func _profile_point(profile: Vector2, angle: float) -> Vector3:
	return Vector3(cos(angle) * profile.x, profile.y, sin(angle) * profile.x)


func _stone(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .83
	return material


func _add_water(radius: float, height: float, sides: int) -> void:
	var water := CylinderMesh.new()
	water.radial_segments = sides
	water.rings = 0
	water.top_radius = radius
	water.bottom_radius = radius
	water.height = .006
	var ripples := ShaderMaterial.new()
	ripples.shader = WATER
	ripples.set_shader_parameter("fountain_center", Vector2(global_position.x, global_position.z))
	water.material = ripples
	var surface := _add_mesh(water)
	surface.position.y = height
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_mesh(mesh: Mesh) -> MeshInstance3D:
	var geometry := MeshInstance3D.new()
	geometry.mesh = mesh
	add_child(geometry)
	return geometry


func _add_collision() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var basin := CylinderShape3D.new()
	basin.radius = COLLISION_RADIUS
	basin.height = .58
	shape.shape = basin
	shape.position.y = .28
	body.add_child(shape)
	add_child(body)


func _add_streams() -> void:
	var drop := SphereMesh.new()
	drop.radius = .025
	drop.height = .068
	drop.radial_segments = 5
	drop.rings = 2
	var water := StandardMaterial3D.new()
	water.albedo_color = Color("#a5d6e5")
	water.roughness = .18
	water.emission_enabled = true
	water.emission = Color("#569cba")
	water.emission_energy_multiplier = .25
	drop.material = water
	_drops = MultiMesh.new()
	_drops.transform_format = MultiMesh.TRANSFORM_3D
	_drops.mesh = drop
	_drops.instance_count = SPOUTS * DROPS_PER_SPOUT
	var streams := MultiMeshInstance3D.new()
	streams.multimesh = _drops
	streams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streams)
