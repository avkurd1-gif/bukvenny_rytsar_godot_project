extends Node3D
## Painted Black Lake as a 3D diorama. Every vertex lies on the camera ray of the
## pixel it shows, so from the home position the picture matches the painting.

const DIR := "res://assets/battle_lab/backdrops/black-lake-3d/"
const SIZE := Vector2(1774, 887)
const FOCAL := 1536.0       # pixels, about a 60 degree horizontal view
const HORIZON := 268.0      # image row of the horizon
const EYE := 4.0            # camera height above the water
const FAR_ROW := 290.0      # far shore; everything above is the sky/forest wall
const MARGIN := 90.0        # overscan, filled with the mirrored painting
const ZOOM := 0.93          # slight crop keeps the mirrored strip out of frame

@export var sway := Vector2(0.4, 0.15)
@export var auto_sway := true

var _camera: Camera3D
var _time := 0.0
var _relief: Image


func _ready() -> void:
	_relief = (load(DIR + "relief.png") as Texture2D).get_image()
	if _relief.is_compressed():
		_relief.decompress()
	_camera = Camera3D.new()
	var near := 0.1
	_camera.set_frustum(near * SIZE.y * ZOOM / FOCAL,
		Vector2(0, -(SIZE.y * 0.5 - HORIZON) / FOCAL * near), near, 1000.0)
	_camera.position = Vector3(0, EYE, 0)
	add_child(_camera)

	var back: Texture2D = load(DIR + "back.png")
	var far_z := FOCAL * EYE / (FAR_ROW - HORIZON)
	_add_grid(back, Rect2(-MARGIN, -MARGIN, SIZE.x + MARGIN * 2, FAR_ROW + MARGIN),
		Vector2i(2, 2), func(_uv: Vector2) -> float: return far_z, 0)
	_add_grid(back, Rect2(-MARGIN, FAR_ROW, SIZE.x + MARGIN * 2, SIZE.y - FAR_ROW + MARGIN),
		Vector2i(240, 160), _ground_depth, 0)

	# Cut-outs stand upright at the depth of their base row.
	_add_card("tree_left", 352.0, 1)
	_add_card("tree_right", 303.0, 1)
	_add_card("front", 885.0, 2)


func _ground_depth(uv: Vector2) -> float:
	var px := Vector2i(clampi(int(uv.x), 0, int(SIZE.x) - 1), clampi(int(uv.y), 0, int(SIZE.y) - 1))
	var flat_z := FOCAL * EYE / maxf(uv.y - HORIZON, FAR_ROW - HORIZON)
	# Stone height grows with its painted size, i.e. shrinks in world units up close.
	var rise := _relief.get_pixelv(px).r * minf(0.85, flat_z * 0.028)
	return flat_z * (EYE - rise) / EYE


func _add_card(layer: String, base_row: float, priority: int) -> void:
	var z := FOCAL * EYE / (base_row - HORIZON)
	_add_grid(load(DIR + layer + ".png"), Rect2(Vector2.ZERO, SIZE).grow(MARGIN), Vector2i(2, 2),
		func(_uv: Vector2) -> float: return z, priority)


func _unproject(px: Vector2, z: float) -> Vector3:
	return Vector3((px.x - SIZE.x * 0.5) * z / FOCAL, EYE - (px.y - HORIZON) * z / FOCAL, -z)


func _add_grid(texture: Texture2D, rect: Rect2, cells: Vector2i, depth: Callable, priority: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in cells.y + 1:
		for i in cells.x + 1:
			var px := rect.position + rect.size * Vector2(float(i) / cells.x, float(j) / cells.y)
			st.set_uv(px / SIZE)
			st.add_vertex(_unproject(px, depth.call(px)))
	for j in cells.y:
		for i in cells.x:
			var a := j * (cells.x + 1) + i
			var b := a + cells.x + 1
			for v in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(v)
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/experiments/black_lake_3d/painted_layer.gdshader")
	material.set_shader_parameter("paint", texture)
	material.render_priority = priority
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	add_child(instance)


func set_view(offset: Vector2) -> void:
	_camera.position = Vector3(offset.x, EYE + offset.y, 0)


func _process(delta: float) -> void:
	if auto_sway:
		_time += delta
		set_view(Vector2(sin(_time * 0.45) * sway.x, sin(_time * 0.31) * sway.y))
