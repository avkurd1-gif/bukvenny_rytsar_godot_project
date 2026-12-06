extends RefCounted

const DECOYS := "АЕИОУЭЫЯЮКНСТ"
const PICKUP_RADIUS := 16.0
const COLUMNS := [.075, .245, .415, .585, .755, .925]
const ROWS := [.21, .47, .73]

var target: String
var missing_index: int
var template: Array[String] = []
var slots: Array[String] = []
var pickups: Array[Dictionary] = []


func show_word(task: Dictionary) -> void:
	target = task["fullWord"]
	var mask: String = task["word"]
	missing_index = mask.find("_")
	template.clear()
	for index: int in mask.length():
		template.append("" if index == missing_index else mask[index])
	slots = template.duplicate()
	pickups.clear()


func extract(last_phase: bool) -> void:
	if last_phase:
		slots.fill("")


func scatter(task: Dictionary, last_phase: bool, bounds: Rect2, knight: Vector2, random: RandomNumberGenerator) -> void:
	pickups.clear()
	if last_phase:
		for slot: int in target.length():
			pickups.append({"letter": target[slot], "slot": slot})
	else:
		pickups.append({"letter": target[missing_index], "slot": missing_index})
	var candidates: Array[String] = []
	for option: String in task["options"]:
		if not target.contains(option):
			candidates.append(option)
	for letter: String in DECOYS:
		if not target.contains(letter) and not candidates.has(letter):
			candidates.append(letter)
	for index: int in range(2):
		pickups.append({"letter": candidates[index], "slot": -1})

	var positions: Array[Vector2] = []
	for row: float in ROWS:
		for column: float in COLUMNS:
			var sway := Vector2(random.randf_range(-6.0, 6.0), random.randf_range(-4.0, 4.0))
			var position := bounds.position + Vector2(column, row) * bounds.size + sway
			if knight.distance_squared_to(position) >= 55.0 * 55.0:
				positions.append(position)
	for index: int in pickups.size():
		var cell := random.randi_range(0, positions.size() - 1)
		pickups[index]["position"] = positions.pop_at(cell)


func collect(point: Vector2, knight_radius: float) -> Dictionary:
	var reach := pow(PICKUP_RADIUS + knight_radius, 2)
	for index: int in pickups.size():
		var item := pickups[index]
		if point.distance_squared_to(item["position"]) <= reach:
			pickups.remove_at(index)
			var slot: int = item["slot"]
			if slot >= 0:
				slots[slot] = item["letter"]
			return item
	return {}


func is_complete() -> bool:
	return not slots.has("")
