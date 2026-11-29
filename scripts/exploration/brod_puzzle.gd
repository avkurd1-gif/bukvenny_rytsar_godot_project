extends Node2D

signal sound_emitted(at: Vector2, audible_radius: float, listener_limit: int, duration: float)
signal hint_requested(text: String)

const STONE_TIME := 12.0
const BOWL_TIME := 20.0

var carrying_stone := false
var rope_set := false
var training_solved := false
var main_solved := false
var stone_in_flight := false
var active_throw: Tween
var flying_stone: Polygon2D

@onready var training_stones := $TrainingStones
@onready var training_throw := $TrainingThrow
@onready var main_stones := $ForkStones
@onready var main_throw := $ForkThrow
@onready var bowl := $MetalBowl
@onready var lever := $RopeMechanism
@onready var barrel: Marker2D = $BarrelImpact
@onready var fork_impact: Marker2D = $ForkImpact
@onready var audio := $"../../Audio"
@onready var puddles: Node2D = $"../InkPuddles"

var ring_time := 0.0
var next_ring := 0.0


func _ready() -> void:
	for target in [training_stones, training_throw, main_stones, main_throw, bowl, lever]:
		target.activated.connect(_on_interacted)
	sound_emitted.connect(_direct_sound)


func _process(delta: float) -> void:
	if ring_time <= 0.0:
		return
	ring_time -= delta
	next_ring -= delta
	if ring_time > 0.0 and next_ring <= 0.0:
		audio.play_sound(audio.Sound.BOWL, bowl.global_position)
		next_ring = 4.0
	queue_redraw()


func restore(checkpoint: int) -> void:
	if checkpoint >= GameState.BrodCheckpoint.FORK:
		solve_training(true)
	if checkpoint >= GameState.BrodCheckpoint.TAVERN:
		solve_main(true)
	_update_prompts()


func solve_training(immediate := false) -> void:
	training_solved = true
	carrying_stone = false
	puddles.get_node("TrainingInk").settle(immediate)
	_update_prompts()


func solve_main(immediate := false) -> void:
	main_solved = true
	carrying_stone = false
	ring_time = 0.0
	for ink in get_tree().get_nodes_in_group("brod_main_ink"):
		ink.settle(immediate)
	_update_prompts()
	queue_redraw()


func reset_distractions() -> void:
	if active_throw != null and active_throw.is_running():
		active_throw.kill()
	if is_instance_valid(flying_stone):
		flying_stone.queue_free()
		flying_stone = null
	stone_in_flight = false
	ring_time = 0.0
	for ink in puddles.get_children():
		if ink.dangerous:
			ink.return_home()
	_update_prompts()
	queue_redraw()


func _on_interacted(target: Area2D) -> void:
	match target:
		training_stones, main_stones:
			carrying_stone = true
			hint_requested.emit("Камень подобран. Подойди к отмеченному месту.")
		training_throw:
			_throw_stone(training_throw.global_position, barrel.global_position, 310.0)
		main_throw:
			_throw_stone(main_throw.global_position, fork_impact.global_position, 230.0)
		bowl:
			rope_set = true
			audio.play_sound(audio.Sound.ROPE, bowl.global_position)
			hint_requested.emit("Верёвка закреплена. Потяни за кольцо у выхода из двора.")
			queue_redraw()
		lever:
			ring_time = BOWL_TIME
			next_ring = 4.0
			audio.play_sound(audio.Sound.BOWL, bowl.global_position)
			sound_emitted.emit(bowl.global_position, 350.0, 3, BOWL_TIME)
			hint_requested.emit("Чаша звенит. Возвращайся на улицу и иди к фонарю.")
	_update_prompts()


func _update_prompts() -> void:
	var can_pick := not carrying_stone and not stone_in_flight
	training_stones.prompt = "Подобрать камень" if can_pick and not training_solved else ""
	training_throw.prompt = "Бросить камень к бочке" if carrying_stone and not training_solved else ""
	main_stones.prompt = "Подобрать камень" if can_pick and training_solved and not main_solved else ""
	main_throw.prompt = "Бросить камень к ограде" if carrying_stone and training_solved and not main_solved else ""
	bowl.prompt = "Закрепить верёвку на чаше" if not rope_set and not main_solved else ""
	lever.prompt = "Потянуть за кольцо" if rope_set and not main_solved else ""
	for target in [training_stones, training_throw, main_stones, main_throw, bowl, lever]:
		target.queue_redraw()
	queue_redraw()


func _throw_stone(from: Vector2, to: Vector2, hearing_range: float) -> void:
	carrying_stone = false
	stone_in_flight = true
	var stone := Polygon2D.new()
	flying_stone = stone
	stone.polygon = PackedVector2Array([Vector2(-4, 2), Vector2(-2, -3), Vector2(3, -4), Vector2(5, 1), Vector2(1, 4)])
	stone.color = Color("#aeb7b8")
	stone.z_index = 4
	add_child(stone)
	stone.global_position = from
	active_throw = create_tween()
	active_throw.tween_method(func(progress: float) -> void:
		stone.global_position = from.lerp(to, progress) - Vector2(0.0, sin(progress * PI) * 67.0)
	, 0.0, 1.0, 0.63)
	active_throw.finished.connect(func() -> void:
		stone.queue_free()
		flying_stone = null
		stone_in_flight = false
		audio.play_sound(audio.Sound.STONE, to)
		sound_emitted.emit(to, hearing_range, 1, STONE_TIME)
		if not training_solved:
			hint_requested.emit("Дождись, пока чернила отползут к бочке, и пройди.")
		else:
			hint_requested.emit("На удар отозвалась только одна лужа.")
		_update_prompts()
	)


func _direct_sound(at: Vector2, audible_radius: float, listener_limit: int, duration: float) -> void:
	var listeners: Array[Node] = []
	for ink in puddles.get_children():
		if ink.dangerous and ink.state != ink.State.SETTLED and ink.home.distance_to(at) <= audible_radius:
			listeners.append(ink)
	listeners.sort_custom(func(first: Node, second: Node) -> bool:
		return first.home.distance_squared_to(at) < second.home.distance_squared_to(at)
	)
	for i: int in range(mini(listener_limit, listeners.size())):
		var ink := listeners[i]
		var destination := at
		if listener_limit > 1:
			destination = ink.settle_position
		ink.hear(destination, duration)


func _draw() -> void:
	if not is_instance_valid(bowl):
		return
	var pivot := Vector2(1440.0, 1000.0)
	var rope_end: Vector2 = bowl.position + Vector2(5.0, -27.0)
	var rope_start: Vector2 = lever.position + Vector2(0.0, -24.0)
	var sag := sin(ring_time * 10.0) * 3.0 if ring_time > 0.0 else 0.0
	var color := Color("#8e8470") if rope_set else Color("#625e50")
	if rope_set:
		draw_polyline(PackedVector2Array([rope_start, pivot + Vector2(0.0, sag), rope_end]), color, 2.0, true)
	else:
		draw_polyline(PackedVector2Array([rope_start, pivot, Vector2(1460.0, 996.0)]), color, 1.8, true)
	if carrying_stone:
		var target: Vector2 = fork_impact.position if training_solved else barrel.position
		draw_set_transform(target, 0.0, Vector2(1.0, 0.54))
		var marker_color := Color(0.67, 0.78, 0.82, 0.68)
		draw_arc(Vector2.ZERO, 21.0, 0.12, 2.9, 24, marker_color, 1.7, true)
		draw_arc(Vector2.ZERO, 21.0, 3.24, 6.04, 24, marker_color, 1.7, true)
		draw_circle(Vector2.ZERO, 2.5, marker_color, true, -1.0, true)
	if ring_time > 0.0:
		var spread := fposmod(BOWL_TIME - ring_time, 1.4) / 1.4
		var tint := Color(0.65, 0.77, 0.83, (1.0 - spread) * 0.28)
		draw_set_transform(bowl.position, 0.0, Vector2(1.0, 0.53))
		draw_arc(Vector2.ZERO, 24.0 + spread * 85.0, 0.0, TAU, 32, tint, 1.2, true)
