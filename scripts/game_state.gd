extends Node

# Хранит прогресс игры между картой и боями.
# current_stage — номер самого дальнего открытого этапа.
# selected_stage — этап, на который игрок сейчас зашёл.

var current_zone: String = "ink_shadows"
var current_stage: int = 1
var selected_stage: int = 1
var completed_stages: Array[int] = []

var hero_max_hp: int = 100
var hero_hp: int = 100


func is_stage_unlocked(stage_id: int) -> bool:
	return stage_id >= 1 and stage_id <= current_stage


func select_stage(stage_id: int) -> void:
	if is_stage_unlocked(stage_id):
		selected_stage = stage_id


func complete_stage(stage_id: int) -> void:
	if stage_id < 1 or stage_id > 4:
		return

	if not completed_stages.has(stage_id):
		completed_stages.append(stage_id)

	# Прохождение старого этапа не закрывает уже открытые этапы.
	current_stage = mini(maxi(current_stage, stage_id + 1), 4)
	selected_stage = stage_id


func complete_current_stage() -> void:
	complete_stage(selected_stage)


func unlock_next_stage() -> void:
	complete_stage(selected_stage)


func reset_hero_hp() -> void:
	hero_hp = hero_max_hp


func reset_progress() -> void:
	current_zone = "ink_shadows"
	current_stage = 1
	selected_stage = 1
	completed_stages.clear()
	hero_hp = hero_max_hp
