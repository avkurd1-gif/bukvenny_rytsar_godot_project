extends RefCounted

const DATA := "res://data/battle_lab/klyaksa.json"
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")

var definition: Dictionary
var stage := 0
var max_hp := 0


func start(data: Dictionary, initial_stage: int) -> void:
	definition = data
	max_hp = int(data["hp"])
	stage = maxi(0, initial_stage)


func phase_data() -> Dictionary:
	return definition["phases"][stage]


func phase_hp(index: int) -> int:
	if index == 0:
		return max_hp
	return roundi(max_hp * float(definition["phases"][index - 1]["floor"]))


func finish_hp() -> int:
	return phase_hp(stage + 1)


func attack(wave_index: int) -> Dictionary:
	var keys: Array = phase_data()["patterns"]
	return definition["patterns"][keys[wave_index % keys.size()]]


func arena_config() -> Dictionary:
	var standard: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Duel.DATA))
	standard["arena"].merge(definition["attack_arena"], true)
	return standard
