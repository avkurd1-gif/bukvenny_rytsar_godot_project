extends RefCounted

const DATA := "res://data/battle_lab/klyaksa.json"

var definition: Dictionary
var options: Dictionary
var stage := 0
var max_hp := 0
var attack_index := 0
var tentacles := 3
var flooded: Array[int] = []
var cleared: Array[int] = []
var last_clean := -1
var stats: Dictionary
var _entry_stats: Dictionary


func start(data: Dictionary, settings: Dictionary) -> void:
	definition = data
	options = settings.duplicate()
	max_hp = clampi(int(settings.get("hp", data["hp"])), 90, 360)
	stats = {
		"time": 0.0, "questions": 0, "correct": 0, "wrong": 0, "missed": {},
		"hits": 0, "damage": 0, "blocks": 0, "cleaned": 0, "powered": 0,
		"phase_times": [0.0, 0.0, 0.0],
	}
	enter_stage(maxi(0, int(settings.get("stage", -1))))


func enter_stage(index: int) -> void:
	stage = index
	_entry_stats = stats.duplicate(true)
	restart_stage()


func restart_stage() -> void:
	stats = _entry_stats.duplicate(true)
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


func is_stage_test() -> bool:
	return int(options.get("stage", -1)) >= 0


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
		stats["cleaned"] += 1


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
		attack["steps"].append(step)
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
	return clampf(float(options.get("flood", definition["flood_width"])), 0.0, 0.125)


func tile_rect(id: int) -> Array:
	var width := flood_width()
	var x := width * floorf(id * .5)
	if id % 2 == 1:
		x = 1.0 - x - width
	return [x, 0.0, width, 1.0]


func arena_config(base: Dictionary) -> Dictionary:
	var result := base.duplicate()
	var arena: Dictionary = base["arena"].duplicate()
	arena["warning"] = clampf(float(options.get("warning", definition["warning"])), 0.35, 1.8)
	arena["projectile_speed"] *= clampf(float(options.get("speed", 1.0)), 0.5, 1.5)
	result["arena"] = arena
	return result


func tick(delta: float) -> void:
	stats["time"] += delta
	stats["phase_times"][stage] += delta


func record_answer(word: String, correct: bool, powered: bool) -> void:
	if correct:
		stats["correct"] += 1
		if powered:
			stats["powered"] += 1
	else:
		stats["wrong"] += 1
		var missed: Dictionary = stats["missed"]
		missed[word] = int(missed.get(word, 0)) + 1


func result_text(health: int) -> String:
	var missed: Array[String] = []
	for word: String in stats["missed"]:
		var count: int = stats["missed"][word]
		missed.append(word if count == 1 else "%s ×%d" % [word, count])
	var times: Array = stats["phase_times"]
	return ("Время %.1f с · I %.1f / II %.1f / III %.1f с\n" +
		"Задания %d · верно %d · ошибок %d\nСлова с ошибками · %s\n" +
		"Попадания %d · урон %d · блоки %d\nОчищения %d · усиленные удары %d · здоровье %d") % [
		stats["time"], times[0], times[1], times[2], stats["questions"], stats["correct"],
		stats["wrong"], "—" if missed.is_empty() else ", ".join(missed),
		stats["hits"], stats["damage"], stats["blocks"], stats["cleaned"], stats["powered"], health,
	]
