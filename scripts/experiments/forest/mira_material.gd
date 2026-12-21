extends RefCounted

# Материал Миры с картой рельефа (аналог knight_material.gd у рыцаря).
# Sprite3D с hframes/vframes передаёт в шейдер UV в координатах всего атласа,
# поэтому текущий кадр шейдеру нужно сообщать отдельно (set_frame).

const SHADER := preload("res://scripts/experiments/forest/mira_finish.gdshader")
const RELIEF := preload("res://assets/exploration/story_walk/mira-walk_relief.png")
const DEFAULT_DIRECTION := Vector3(-.5200, .6293, .5775)


static func make(sprite: Sprite3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("frames", sprite.texture)
	material.set_shader_parameter("relief_map", RELIEF)
	material.set_shader_parameter("texel", Vector2.ONE / sprite.texture.get_size())
	material.set_shader_parameter("key_direction", DEFAULT_DIRECTION)
	set_frame(material, sprite)
	return material


static func set_frame(material: ShaderMaterial, sprite: Sprite3D) -> void:
	var size := sprite.texture.get_size()
	var cell := size / Vector2(sprite.hframes, sprite.vframes)
	var origin := Vector2(sprite.frame_coords) * cell
	material.set_shader_parameter("frame_rect", Vector4(origin.x / size.x, origin.y / size.y, cell.x / size.x, cell.y / size.y))
	material.set_shader_parameter("flipped", sprite.flip_h)
