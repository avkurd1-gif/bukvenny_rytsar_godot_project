extends Node

# Хранит прогресс игры между картой и боями.
# current_stage — номер самого дальнего открытого этапа.
# selected_stage — этап, на который игрок сейчас зашёл.

enum BrodCheckpoint { INTRO, ENTRANCE, FORK, TAVERN, TAVERN_COMIC, BATTLE, DEPARTURE, COMPLETE }

const BROD_EXPLORATION := "res://scenes/exploration/TikhiyBrodExploration.tscn"
const BROD_COMIC := "res://scenes/story/TikhiyBrodComic.tscn"
const BATTLE_SCENE := "res://scenes/battle/Battle.tscn"
const WORLD_MAP := "res://scenes/map/WorldMap.tscn"
const SAVE_PATH := "user://story_progress.cfg"

var brod_checkpoint: BrodCheckpoint = BrodCheckpoint.INTRO
var brod_replay := false
var replay_checkpoint: BrodCheckpoint = BrodCheckpoint.INTRO

var current_zone: String = "ink_shadows"
var current_stage: int = 1
var selected_stage: int = 1
var completed_stages: Array[int] = []

var hero_max_hp: int = 100
var hero_hp: int = 100


func _ready() -> void:
	var progress := ConfigFile.new()
	if progress.load(SAVE_PATH) != OK:
		return
	for stage_id: int in range(1, 5):
		if progress.get_value("map", "stage_%d_completed" % stage_id, false) == true:
			completed_stages.append(stage_id)
			current_stage = mini(stage_id + 1, 4)
	brod_checkpoint = clampi(
		int(progress.get_value("tikhiy_brod", "checkpoint", BrodCheckpoint.INTRO)),
		BrodCheckpoint.INTRO, BrodCheckpoint.COMPLETE
	) as BrodCheckpoint


func get_brod_checkpoint() -> BrodCheckpoint:
	return replay_checkpoint if brod_replay else brod_checkpoint


func start_brod_replay(checkpoint: BrodCheckpoint = BrodCheckpoint.INTRO) -> void:
	brod_replay = true
	replay_checkpoint = checkpoint


func save_brod_checkpoint(checkpoint: BrodCheckpoint) -> void:
	if brod_replay:
		if checkpoint > replay_checkpoint:
			replay_checkpoint = checkpoint
		return
	if checkpoint > brod_checkpoint:
		brod_checkpoint = checkpoint
		_save_progress()


func open_tikhiy_brod() -> void:
	select_stage(1)
	match get_brod_checkpoint():
		BrodCheckpoint.INTRO, BrodCheckpoint.TAVERN_COMIC, BrodCheckpoint.DEPARTURE:
			get_tree().change_scene_to_file(BROD_COMIC)
		BrodCheckpoint.ENTRANCE, BrodCheckpoint.FORK, BrodCheckpoint.TAVERN:
			get_tree().change_scene_to_file(BROD_EXPLORATION)
		BrodCheckpoint.BATTLE:
			get_tree().change_scene_to_file(BATTLE_SCENE)
		BrodCheckpoint.COMPLETE:
			brod_replay = false
			get_tree().change_scene_to_file(WORLD_MAP)


func _save_progress() -> void:
	var progress := ConfigFile.new()
	for stage_id: int in completed_stages:
		progress.set_value("map", "stage_%d_completed" % stage_id, true)
	progress.set_value("tikhiy_brod", "checkpoint", brod_checkpoint)
	var temporary_path := SAVE_PATH + ".tmp"
	var result := progress.save(temporary_path)
	if result == OK:
		result = DirAccess.rename_absolute(temporary_path, SAVE_PATH)
	if result != OK:
		push_warning("Не удалось сохранить сюжетный прогресс: %s" % error_string(result))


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
	if stage_id == 1 and get_brod_checkpoint() == BrodCheckpoint.BATTLE:
		if brod_replay:
			replay_checkpoint = BrodCheckpoint.DEPARTURE
		else:
			brod_checkpoint = BrodCheckpoint.DEPARTURE
	_save_progress()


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
	brod_checkpoint = BrodCheckpoint.INTRO
	brod_replay = false
	_save_progress()
