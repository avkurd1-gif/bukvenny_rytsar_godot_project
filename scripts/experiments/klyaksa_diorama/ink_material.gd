extends RefCounted

const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")
const FINISH := preload("res://scripts/experiments/klyaksa_diorama/ink_finish.gdshader")
const RELIEF := preload("res://assets/battle_lab/fighters/klaksa/front_relief.res")


static func make() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FINISH
	material.set_shader_parameter("relief_map", RELIEF)
	material.set_shader_parameter("actor_texel", Vector2.ONE / Art.ATLAS.get_size())
	return material
