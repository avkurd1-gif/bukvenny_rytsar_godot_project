extends Node
## Отдельный менеджер сюжетного прохождения. Добавить как Autoload: StoryFlow.
## Хранит этап кампании в памяти на время запуска игры.

const BATTLE_SCENE: String = "res://scenes/battle/Battle.tscn"
const COMIC_SCENE: String = "res://letter_knight_story_addon/scenes/ComicPlaceholder.tscn"
const END_SCENE: String = "res://letter_knight_story_addon/scenes/EndPlaceholder.tscn"
const MAIN_SCENE := "res://scenes/main/Main.tscn"
const MAP_SCENE := "res://scenes/map/WorldMap.tscn"
const MENU_SCENE: String = "res://letter_knight_story_addon/scenes/StoryMenuDemo.tscn"

# Первый Кляксёныш у вывески — сюжетный. Три следующих — один игровой бой.
const STEPS := [
	{"kind": "comic", "id": "ep1_intro"},
	{"kind": "battle", "enemy": "klaksyonok"},
	{"kind": "comic", "id": "ep1_after"},
	{"kind": "comic", "id": "ep2_mira"},
	{"kind": "comic", "id": "ep3_svetlogorye"},
	{"kind": "comic", "id": "ep4_swamp_before"},
	{"kind": "battle", "enemy": "klaksa"},
	{"kind": "comic", "id": "ep4_swamp_after"},
	{"kind": "comic", "id": "ep5_library_before"},
	{"kind": "battle", "enemy": "spider"},
	{"kind": "comic", "id": "ep5_basement_before"},
	{"kind": "battle", "enemy": "wizard"},
	{"kind": "comic", "id": "ep5_castle_collapse"},
	{"kind": "comic", "id": "ep6_slovozhor_before"},
	{"kind": "battle", "enemy": "slovoed"},
	{"kind": "comic", "id": "ep6_finale"},
	{"kind": "end"},
]

var story_active: bool = false
var _demo_run := false
var _has_progress := false
var step_index: int = 0
var current_enemy_id: String = ""


func start_new_story() -> void:
	var scene_path := get_tree().current_scene.scene_file_path
	if scene_path == MENU_SCENE or scene_path == MAIN_SCENE:
		_demo_run = scene_path == MENU_SCENE
	_has_progress = true
	story_active = true
	step_index = 0
	current_enemy_id = ""
	_open_step()


func resume_story() -> void:
	if not _has_progress:
		start_new_story()
		return
	story_active = true
	_open_step()


func is_story_battle() -> bool:
	return story_active and get_current_step().get("kind") == "battle"


func get_current_step() -> Dictionary:
	if step_index < 0 or step_index >= STEPS.size():
		return {"kind": "end"}
	return STEPS[step_index]


func get_current_comic_id() -> String:
	return str(get_current_step().get("id", ""))


func get_current_enemy_id() -> String:
	if get_current_step().get("kind", "") == "battle":
		return str(get_current_step().get("enemy", ""))
	return current_enemy_id


func finish_comic_segment() -> void:
	if not story_active:
		return
	if get_current_step().get("kind", "") != "comic":
		push_warning("StoryFlow: ожидается комикс, а не " + str(get_current_step()))
		return
	step_index += 1
	_open_step()


func finish_battle_and_continue() -> void:
	# Вызывать только ПОСЛЕ ПОБЕДЫ и после нажатия «Дальше по сюжету».
	if not story_active:
		return
	if get_current_step().get("kind", "") != "battle":
		push_warning("StoryFlow: текущий этап не является боем.")
		return
	step_index += 1
	_open_step()


func open_demo_step(target_index: int) -> void:
	# Только для проверки из демонстрационного меню.
	if target_index < 0 or target_index >= STEPS.size():
		return
	_demo_run = true
	_has_progress = true
	story_active = true
	step_index = target_index
	_open_step()


func open_world_map() -> void:
	_demo_run = false
	story_active = false
	_change_scene(MAP_SCENE)


func return_to_menu() -> void:
	story_active = false
	_change_scene(MENU_SCENE if _demo_run else MAIN_SCENE)


func return_to_demo_menu() -> void:
	_change_scene(MENU_SCENE)


func _open_step() -> void:
	var step: Dictionary = get_current_step()
	match str(step.get("kind", "end")):
		"comic":
			current_enemy_id = ""
			_change_scene(COMIC_SCENE)
		"battle":
			current_enemy_id = str(step.get("enemy", "klaksyonok"))
			_change_scene(BATTLE_SCENE)
		_:
			current_enemy_id = ""
			_change_scene(END_SCENE)


func _change_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_error("StoryFlow: не найдена сцена: " + path)
		return
	var err: Error = get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("StoryFlow: ошибка открытия %s (код %s)" % [path, str(err)])
