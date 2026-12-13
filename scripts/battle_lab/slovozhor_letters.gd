extends RefCounted

const PICKUP_RADIUS := 16.0
const COLUMNS := [.075, .245, .415, .585, .755, .925]
const ROWS := [.21, .47, .73]

var target: Array[String] = []
var missing_slots: Array[int] = []
var template: Array[String] = []
var slots: Array[String] = []
var pickups: Array[Dictionary] = []


func show_word(task: Dictionary) -> void:
	var mask: String = task["word"]
	var answers: Array = task["answers"]
	target.clear()
	missing_slots.clear()
	template.clear()
	for index: int in mask.length():
		var glyph := mask[index]
		if glyph == "_":
			target.append(answers[missing_slots.size()])
			missing_slots.append(index)
			template.append("")
		else:
			target.append(glyph)
			template.append(glyph)
	slots = template.duplicate()
	pickups.clear()


func extract(last_phase: bool) -> void:
	if last_phase:
		slots.fill("")


func scatter(task: Dictionary, last_phase: bool, bounds: Rect2, knight: Vector2, random: RandomNumberGenerator) -> void:
	pickups.clear()
	var needed_slots := range(target.size()) if last_phase else missing_slots
	for slot: int in needed_slots:
		pickups.append({"letter": target[slot], "slot": slot})
	var candidates: Array[String] = []
	var valid_letters: Array = target if last_phase else task["answers"]
	for option: String in task["options"]:
		if not valid_letters.has(option):
			candidates.append(option)
	for index: int in mini(2, candidates.size()):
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
