extends MeshInstance3D

const REEDS := preload("res://scripts/exploration_walk/brod_walk_reeds.gdshader")
const TUFTS := [
	Vector2(5.3, 16.8), Vector2(5.8, 13.5), Vector2(6.8, 11.8),
	Vector2(5.3, 8.2), Vector2(6.1, 5.6), Vector2(5.6, 1.5), Vector2(7.0, -.1),
	Vector2(6.1, -3.5), Vector2(5.7, -7.6), Vector2(5.3, -10.0),
	Vector2(6.2, -12.6), Vector2(5.5, -18.4), Vector2(5.7, -21.4),
	Vector2(-3.9, 11.6), Vector2(-4.2, 8.0), Vector2(-4.0, -.5), Vector2(-4.2, -8.8),
]
const TIPS := [Color("#697959"), Color("#59664e"), Color("#77805c"), Color("#747251")]
const ROOT_COLOR := Color("#253633")


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1279
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tuft: Vector2 in TUFTS:
		for blade: int in range(rng.randi_range(16, 25)):
			var angle := rng.randf_range(0.0, TAU)
			var root_offset := Vector2.from_angle(angle) * rng.randf_range(.03, .56)
			var root_point := Vector3(tuft.x + root_offset.x * .78, .015, tuft.y + root_offset.y * 1.7)
			var half_width := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(.025, .065)
			var height := rng.randf_range(.23, .83)
			var bend := Vector3(root_offset.x, 0, root_offset.y) * rng.randf_range(.28, .72)
			var mid := root_point + Vector3.UP * height * .58 + bend * .37
			var tip := root_point + Vector3.UP * height + bend
			var tip_color: Color = TIPS[rng.randi_range(0, TIPS.size() - 1)]
			var left := root_point - half_width
			var right := root_point + half_width
			var mid_left := mid - half_width * .70
			var mid_right := mid + half_width * .70
			var middle_color := ROOT_COLOR.lerp(tip_color, .56)
			_vertex(surface, left, ROOT_COLOR, 0.0)
			_vertex(surface, right, ROOT_COLOR, 0.0)
			_vertex(surface, mid_left, middle_color, .58)
			_vertex(surface, mid_left, middle_color, .58)
			_vertex(surface, right, ROOT_COLOR, 0.0)
			_vertex(surface, mid_right, middle_color, .58)
			_vertex(surface, mid_left, middle_color, .58)
			_vertex(surface, mid_right, middle_color, .58)
			_vertex(surface, tip, tip_color, 1.0)
	mesh = surface.commit()
	var material := ShaderMaterial.new()
	material.shader = REEDS
	material.set_shader_parameter("lantern_position", ($"../TavernLantern" as OmniLight3D).global_position)
	material_override = material


func _vertex(surface: SurfaceTool, at: Vector3, color: Color, blade_height: float) -> void:
	surface.set_color(color)
	surface.set_uv(Vector2(0.0, blade_height))
	surface.add_vertex(at)
