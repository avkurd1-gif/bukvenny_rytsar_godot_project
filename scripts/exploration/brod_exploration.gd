extends Node2D

const INTRO_HINT := "WASD / стрелки — движение   •   E — действие   •   Esc — пауза"

var progress: int
var transitioning := false
var retreating := false
var reached_staging_area := false
var reached_courtyard := false
var focused_interaction: Area2D

@onready var player := $World/Player
@onready var puzzles := $World/PuzzleObjects
@onready var puddles: Node2D = $World/InkPuddles
@onready var ui := $UI
@onready var audio := $Audio
@onready var start: Marker2D = $SafePoints/Entrance
@onready var staging: Marker2D = $SafePoints/BeforeBarrel
@onready var fork: Marker2D = $SafePoints/Fork
@onready var courtyard: Marker2D = $SafePoints/CourtyardExit
@onready var tavern: Marker2D = $SafePoints/AfterPuddles


func _ready() -> void:
	if GameState.get_brod_checkpoint() > GameState.BrodCheckpoint.TAVERN:
		GameState.start_brod_replay(GameState.BrodCheckpoint.ENTRANCE)
	GameState.save_brod_checkpoint(GameState.BrodCheckpoint.ENTRANCE)
	progress = GameState.get_brod_checkpoint()
	puzzles.restore(progress)
	match progress:
		GameState.BrodCheckpoint.FORK:
			player.place_at(fork.global_position)
		GameState.BrodCheckpoint.TAVERN:
			player.place_at(tavern.global_position)
		_:
			player.place_at(start.global_position)
			ui.show_hint(INTRO_HINT, 12.0)
	_update_objective()
	player.stepped.connect(_on_step)
	player.interaction_requested.connect(_on_interact)
	puzzles.hint_requested.connect(ui.show_hint)
	for ink in puddles.get_children():
		ink.touched.connect(_on_ink_touched)


func _physics_process(_delta: float) -> void:
	if transitioning or retreating:
		return
	var nearest := _nearest_interaction()
	if nearest != focused_interaction:
		if is_instance_valid(focused_interaction):
			focused_interaction.set_focused(false)
		focused_interaction = nearest
		if nearest != null:
			nearest.set_focused(true)
	ui.set_prompt(nearest.prompt if nearest != null else "")


func _on_interact() -> void:
	var target := _nearest_interaction()
	if target != null:
		target.interact()


func _nearest_interaction() -> Area2D:
	var best: Area2D
	var best_distance := INF
	for target in player.interaction_area.get_overlapping_areas():
		if not target.has_method("interact") or target.prompt.is_empty():
			continue
		var distance: float = player.global_position.distance_squared_to(target.global_position)
		if distance < best_distance:
			best = target
			best_distance = distance
	return best


func _on_step(at: Vector2) -> void:
	audio.play_sound(audio.Sound.STEP, at)
	puddles.get_node("StepInk").hear_step(at)


func _on_ink_touched(body: Node2D) -> void:
	if body == player and not retreating and not transitioning:
		retreating = true
		player.can_move = false
		call_deferred("_retreat")


func _retreat() -> void:
	var safe_points: Array[Marker2D] = [start]
	if reached_staging_area:
		safe_points.append(staging)
	if progress >= GameState.BrodCheckpoint.FORK:
		safe_points.append(fork)
	if reached_courtyard:
		safe_points.append(courtyard)
	if progress >= GameState.BrodCheckpoint.TAVERN:
		safe_points.append(tavern)
	var closest := safe_points[0]
	for point in safe_points:
		if point.global_position.distance_squared_to(player.global_position) < closest.global_position.distance_squared_to(player.global_position):
			closest = point
	puzzles.reset_distractions()
	player.place_at(closest.global_position)
	ui.set_prompt("")
	ui.show_hint("Рыцарь отступил от чернил. Попробуй снова.")
	await get_tree().create_timer(0.45, false).timeout
	retreating = false
	player.can_move = true


func _on_step_hint(body: Node2D) -> void:
	if body == player:
		ui.show_hint("От шагов на чернилах расходятся круги.")
		$StoryTriggers/StepHint.set_deferred("monitoring", false)


func _on_staging_area(body: Node2D) -> void:
	if body == player and not reached_staging_area:
		reached_staging_area = true
		if progress == GameState.BrodCheckpoint.ENTRANCE:
			ui.show_hint("Большая лужа закрыла улицу. У обочины лежат камни.")


func _on_training_crossed(body: Node2D) -> void:
	if body != player or progress >= GameState.BrodCheckpoint.FORK or retreating:
		return
	var ink := puddles.get_node("TrainingInk")
	if not ink.has_moved_aside():
		_on_ink_touched(player)
		return
	progress = GameState.BrodCheckpoint.FORK
	GameState.save_brod_checkpoint(GameState.BrodCheckpoint.FORK)
	puzzles.solve_training()
	_update_objective()
	ui.show_hint("Проход открыт. На развилке осмотрись у ограды.")


func _on_courtyard(body: Node2D) -> void:
	if body == player and not reached_courtyard and progress == GameState.BrodCheckpoint.FORK:
		reached_courtyard = true
		ui.show_hint("Во дворе висит металлическая чаша. От неё тянется верёвка.")


func _on_main_crossed(body: Node2D) -> void:
	if body != player or progress != GameState.BrodCheckpoint.FORK or retreating:
		return
	for ink in get_tree().get_nodes_in_group("brod_main_ink"):
		if not ink.has_moved_aside():
			_on_ink_touched(player)
			return
	progress = GameState.BrodCheckpoint.TAVERN
	GameState.save_brod_checkpoint(GameState.BrodCheckpoint.TAVERN)
	puzzles.solve_main()
	_update_objective()
	ui.show_hint("Дорога свободна. Подойди к вывеске под фонарём.")


func _on_tavern_entered(body: Node2D) -> void:
	if body != player or progress != GameState.BrodCheckpoint.TAVERN or transitioning or retreating:
		return
	transitioning = true
	player.can_move = false
	ui.set_prompt("")
	$StoryTriggers/TavernTrigger.set_deferred("monitoring", false)
	GameState.save_brod_checkpoint(GameState.BrodCheckpoint.TAVERN_COMIC)
	call_deferred("_open_tavern_comic")


func _open_tavern_comic() -> void:
	get_tree().change_scene_to_file(GameState.BROD_COMIC)


func _update_objective() -> void:
	match progress:
		GameState.BrodCheckpoint.ENTRANCE:
			ui.set_objective("Найди дорогу к таверне")
		GameState.BrodCheckpoint.FORK:
			ui.set_objective("Освободи главную улицу")
		GameState.BrodCheckpoint.TAVERN:
			ui.set_objective("Подойди к вывеске")
