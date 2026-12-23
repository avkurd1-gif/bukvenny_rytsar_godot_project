extends Node3D
## Black Lake in real 3D: a water plane, closed solids for stones and trees, a
## sky ring and a moon that casts live shadows. All colour comes from the painting.

const DIR := "res://assets/battle_lab/backdrops/black-lake-full3d/"
const HERE := "res://scripts/experiments/black_lake_full3d/"
const SIZE := Vector2(1774, 887)
const FOCAL := 1536.0
const HORIZON := 268.0
const EYE := 4.0
const PIVOT := Vector3(0, 0, -24)   # the camera circles this point
const RING := 330.0

@export var auto_orbit := true

var _camera: Camera3D
var _time := 0.0


func _ready() -> void:
	_camera = Camera3D.new()
	var near := 0.2
	_camera.set_frustum(near * SIZE.y / FOCAL,
		Vector2(0, -(SIZE.y * 0.5 - HORIZON) / FOCAL * near), near, 1500.0)
	add_child(_camera)
	set_view(0.0, 0.0)

	var moon := DirectionalLight3D.new()
	# The painted moon hangs far away on the left, so shadows fall towards us and right.
	moon.look_at_from_position(Vector3.ZERO, Vector3(0.42, -0.55, 0.72), Vector3.UP)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 90.0
	add_child(moon)

	_add_water()
	_add_sky()
	var objects: Texture2D = load(DIR + "objects.png")
	var solid := _material("painted_solid.gdshader", objects)
	for data: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(DIR + "solids.json")):
		_add_solid(data, solid)


func _material(shader: String, texture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(HERE + shader)
	material.set_shader_parameter("paint", texture)
	return material


func _unproject(px: Vector2, z: float) -> Vector3:
	return Vector3((px.x - SIZE.x * 0.5) * z / FOCAL, EYE - (px.y - HORIZON) * z / FOCAL, -z)


func _add_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 340)
	var water := MeshInstance3D.new()
	water.mesh = plane
	water.position = Vector3(0, 0, -165)
	water.material_override = _material("painted_water.gdshader", load(DIR + "ground.png"))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _add_sky() -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = RING
	cylinder.bottom_radius = RING
	cylinder.height = 260.0
	cylinder.radial_segments = 96
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	var sky := MeshInstance3D.new()
	sky.mesh = cylinder
	sky.position = Vector3(0, 120, 0)
	sky.material_override = _material("painted_sky.gdshader", load(DIR + "sky.png"))
	sky.material_override.set_shader_parameter("around", load(DIR + "sky_around.png"))
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)


## Inflates a painted outline into a closed body: a front and a back shell that
## meet at the silhouette. From the home view it projects back onto the painting.
func _add_solid(data: Dictionary, material: Material) -> void:
	var rows: Array = data.t
	var step: float = data.step
	var depth := FOCAL * EYE / (float(data.base) - HORIZON)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width: int = rows[0].size()
	for side in [-1.0, 1.0]:
		for j in rows.size():
			for i in width:
				var px := Vector2(data.x + i * step, data.y + j * step)
				var z: float = depth + side * maxf(rows[j][i], 0.0) * depth / FOCAL
				st.set_uv(px / SIZE)
				st.add_vertex(_unproject(px, z))
	for shell in 2:
		var first := shell * rows.size() * width
		for j in rows.size() - 1:
			for i in width - 1:
				if rows[j][i] < 0 or rows[j][i + 1] < 0 or rows[j + 1][i] < 0 or rows[j + 1][i + 1] < 0:
					continue
				var a := first + j * width + i
				for v in [a, a + 1, a + width, a + 1, a + width + 1, a + width]:
					st.add_index(v)
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	add_child(instance)


## yaw in radians around the lake, lift in metres.
func set_view(yaw: float, lift: float) -> void:
	var offset := (-PIVOT).rotated(Vector3.UP, yaw)
	_camera.position = PIVOT + offset + Vector3(0, EYE + lift, 0)
	_camera.rotation = Vector3(0, yaw, 0)


func _process(delta: float) -> void:
	if auto_orbit:
		_time += delta
		set_view(sin(_time * 0.35) * 0.28, 0.0)
