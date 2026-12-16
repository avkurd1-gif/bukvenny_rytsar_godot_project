extends RefCounted

const SHADER := preload("res://scripts/experiments/knight_lighting/stand_finish.gdshader")
const LAKE_RELIEF := preload("res://assets/battle_lab/fighters/knight/brod_exit_128_relief.res")
const WALK_RELIEF := preload("res://assets/battle_lab/fighters/knight/brod_walk_relief.res")
const DEFAULT_DIRECTION := Vector3(-.5200, .6293, .5775)


static func make(atlas: AtlasTexture, relief: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("frames", atlas.atlas)
	material.set_shader_parameter("relief_map", relief)
	material.set_shader_parameter("texel", Vector2.ONE / atlas.atlas.get_size())
	material.set_shader_parameter("finish", 3)
	material.set_shader_parameter("roughness", .37)
	material.set_shader_parameter("key_direction", DEFAULT_DIRECTION)
	set_frame(material, atlas)
	return material


static func frame_rect(atlas: AtlasTexture) -> Vector4:
	var size := atlas.atlas.get_size()
	var frame := Rect2(atlas.region.position / size, atlas.region.size / size)
	return Vector4(frame.position.x, frame.position.y, frame.size.x, frame.size.y)


static func set_frame(material: ShaderMaterial, atlas: AtlasTexture) -> void:
	material.set_shader_parameter("frame_rect", frame_rect(atlas))
