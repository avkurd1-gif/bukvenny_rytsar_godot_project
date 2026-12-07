extends MultiMeshInstance3D

const LEAF_SHADER := preload("res://scripts/exploration_walk/brod_walk_leaves.gdshader")
const COUNT := 34
const COLORS := [Color("#6f6850"), Color("#655247"), Color("#726b52"), Color("#8d6c51")]

var _starts := PackedVector3Array()
var _sizes := PackedFloat32Array()
var _time := 0.0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(.74, 1.0)
	var material := ShaderMaterial.new()
	material.shader = LEAF_SHADER
	material.set_shader_parameter("lantern_position", ($"../TavernLantern" as OmniLight3D).global_position)
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	multimesh.custom_aabb = AABB(Vector3(-2.5, 0, -28), Vector3(11.0, 3.0, 49.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 38411
	for index: int in range(COUNT):
		_starts.append(Vector3(rng.randf_range(-1.7, 7.5), rng.randf_range(.23, 1.7), rng.randf_range(0, 47.0)))
		_sizes.append(rng.randf_range(.14, .29))
		multimesh.set_instance_color(index, COLORS[index % COLORS.size()])
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var gust := .52 * sin(_time * .72) + .22 * sin(_time * 1.9)
	for index: int in range(COUNT):
		var start := _starts[index]
		var flutter := _time * (1.8 + start.y) + index * 1.31
		var shift := fposmod(start.z + _time * (.66 + start.y * .36) + gust, 47.0)
		var fade := maxf(.001, smoothstep(0.0, 2.5, minf(shift, 47.0 - shift)))
		var lift := maxf(.09, start.y + sin(flutter * .61) * .28 + gust * .12)
		var at := Vector3(start.x + .51 * sin(flutter * .37), lift, shift - 27.0)
		var pose := Basis.from_euler(Vector3(flutter, PI * .5 + .48 * sin(flutter), .44 * cos(flutter * .5)))
		multimesh.set_instance_transform(index, Transform3D(pose.scaled(Vector3.ONE * _sizes[index] * fade), at))
