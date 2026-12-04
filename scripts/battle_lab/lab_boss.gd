extends RefCounted

const DATA := "res://data/battle_lab/klyaksa.json"
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")

var definition: Dictionary
var stage := 0
var max_hp := 0
var attack_index := 0
var tentacles := 3
var flooded: Array[int] = []
var cleared: Array[int] = []
var last_clean := -1
var _attack_scale := 1.0


func start(data: Dictionary, settings: Dictionary) -> void:
	definition = data
	max_hp = int(data["hp"])
	enter_stage(maxi(0, int(settings.get("stage", -1))))


func enter_stage(index: int) -> void:
	stage = index
	attack_index = 0
	tentacles = 3
	flooded.clear()
	cleared.clear()
	last_clean = -1


func phase_data() -> Dictionary:
	return definition["phases"][stage]


func phase_hp(index: int) -> int:
	if index == 0:
		return max_hp
	return roundi(max_hp * float(definition["phases"][index - 1]["floor"]))


func finish_hp() -> int:
	return phase_hp(stage + 1)


func cleared_enough() -> bool:
	return stage == 1 and cleared.size() >= int(definition["flood_goal"])


func golden_hit(new_hp: int) -> void:
	last_clean = -1
	if stage == 0:
		var ratio := float(new_hp - finish_hp()) / float(max_hp - finish_hp())
		tentacles = clampi(ceili(ratio * 3.0), 0, 3)
	elif stage == 1 and not flooded.is_empty():
		# Remove an inside edge first so every reclaimed strip joins the center.
		last_clean = flooded.pop_back()
		cleared.append(last_clean)


func next_pattern(forced: String) -> String:
	var keys: Array = phase_data()["patterns"]
	var key: String = forced if keys.has(forced) else keys[attack_index % keys.size()]
	attack_index += 1
	return key


func prepare_attack(key: String) -> Dictionary:
	var source: Dictionary = definition["patterns"][key]
	var attack := {"name": source["name"], "steps": []}
	for step: Dictionary in source["steps"]:
		if tentacles < int(step.get("arms", 1)):
			continue
		var cue := step.duplicate()
		for property: String in ["radius", "area_radius"]:
			if cue.has(property):
				cue[property] = float(cue[property]) * _attack_scale
		attack["steps"].append(cue)
	if stage != 1 or flood_width() <= 0.0:
		return attack
	var new_tiles: Array[int] = []
	var quota := int(definition["flood_opening"]) if attack_index == 1 else 1
	for id: int in range(4):
		if quota <= 0:
			break
		var anchored := id < 2 or flooded.has(id - 2)
		if anchored and not flooded.has(id) and not cleared.has(id):
			flooded.append(id)
			new_tiles.append(id)
			quota -= 1
	for id: int in flooded:
		var activation := float(definition["flood_warning"]) if new_tiles.has(id) else 0.0
		var stagger := float(definition["flood_stagger"]) if attack_index == 1 and id >= 2 else 0.0
		attack["steps"].append({
			"kind": "flood", "at": activation + stagger if activation > 0.0 else 0.0, "warning": activation,
			"box": tile_rect(id), "damage": definition["flood_damage"],
			"expansion": definition["flood_expansion"] if activation > 0.0 else 0.0,
			"grow_from": "left" if id % 2 == 0 else "right",
			"duration": float(phase_data()["duration"]),
		})
	return attack


func flood_width() -> float:
	return float(definition["flood_width"])


func tile_rect(id: int) -> Array:
	var width := flood_width()
	var x := width * floorf(id * .5)
	if id % 2 == 1:
		x = 1.0 - x - width
	return [x, 0.0, width, 1.0]


func arena_config(base: Dictionary) -> Dictionary:
	var result := base.duplicate()
	var arena: Dictionary = base["arena"].duplicate()
	var standard: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Duel.DATA))
	var dimensions: Dictionary = standard["arena"]
	_attack_scale = float(dimensions["width"]) / float(arena["width"])
	for key: String in ["projectile_speed", "projectile_radius", "puddle_radius"]:
		arena[key] = float(arena[key]) * _attack_scale
	for key: String in ["width", "height", "spawn"]:
		arena[key] = dimensions[key]
	result["hero"] = standard["hero"]
	arena["warning"] = definition["warning"]
	result["arena"] = arena
	return result
