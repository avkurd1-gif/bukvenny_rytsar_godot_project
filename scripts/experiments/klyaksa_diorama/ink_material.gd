extends RefCounted

const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")
const FINISH := preload("res://scripts/experiments/klyaksa_diorama/ink_finish.gdshader")
const RELIEF := preload("res://assets/battle_lab/fighters/klaksa/front_relief.res")
const IDLE_ATLAS := preload("res://assets/battle_lab/fighters/klaksa/front_idle_smooth.png")
const IDLE_RELIEF := preload("res://assets/battle_lab/fighters/klaksa/front_idle_smooth_relief.res")
const ATTACK_ATLAS := preload("res://assets/battle_lab/fighters/klaksa/tentacle_attack.png")
const ATTACK_RELIEF := preload("res://assets/battle_lab/fighters/klaksa/tentacle_attack_relief.res")
const ATTACK_FLOW := preload("res://assets/battle_lab/fighters/klaksa/tentacle_attack_flow.png")


static func make() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FINISH
	material.set_shader_parameter("relief_map", RELIEF)
	material.set_shader_parameter("actor_texel", Vector2.ONE / Art.ATLAS.get_size())
	material.set_shader_parameter("idle_relief_map", IDLE_RELIEF)
	material.set_shader_parameter("idle_texel", Vector2.ONE / IDLE_ATLAS.get_size())
	material.set_shader_parameter("idle_frames", IDLE_ATLAS)
	material.set_shader_parameter("attack_relief_map", ATTACK_RELIEF)
	material.set_shader_parameter("attack_texel", Vector2.ONE / ATTACK_ATLAS.get_size())
	material.set_shader_parameter("attack_frames", ATTACK_ATLAS)
	material.set_shader_parameter("attack_flow_map", ATTACK_FLOW)
	return material
