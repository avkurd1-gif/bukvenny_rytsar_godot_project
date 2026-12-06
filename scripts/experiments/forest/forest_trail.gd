extends Control

signal lab_requested

enum Stage { WALK, ARRIVAL, BATTLE, AFTERMATH, EXIT, FINISHED }

const World := preload("res://scripts/experiments/forest/forest_world.gd")
const HUD := preload("res://scripts/experiments/forest/forest_hud.gd")
const Klyaksa := preload("res://scripts/battle_lab/klyaksa_duel.gd")
const DUEL := preload("res://scenes/experiments/KlyaksaDuel.tscn")
const VIEW_SIZE := Vector2i(1024, 576)
const ARRIVAL := [
	"Там, где деревья подходили вплотную к воде, начинались владения чернильной скверны.",
	"Вода зашевелилась. Из чернил показались щупальца. «Значит, вот откуда они появляются…»",
]
const AFTERMATH := [
	"Болото затихло. На дне под слоем чернил проступили буквы, выложенные по кругу.",
	"«Эти создания не появились сами собой… Кто-то управляет ими». Рыцарь повернул к Светлогорью.",
]

@onready var viewport_box: SubViewportContainer = $ViewportBox
@onready var world: World = $ViewportBox/Viewport/Forest
@onready var hud: HUD = $HUD

var stage := Stage.WALK
var duel: Klyaksa
var tempo := 1.0
var immortal := false
var _page := 0


func _ready() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	get_window().content_scale_size = VIEW_SIZE
	hud.build()
	hud.show_trail(false)
	hud.continued.connect(_advance)
	hud.lab_requested.connect(_return_to_lab)
	world.shore_reached.connect(_arrive)
	world.trail_left.connect(_finish)


func _physics_process(_delta: float) -> void:
	if stage in [Stage.WALK, Stage.EXIT]:
		world.direction = hud.direction()


func _unhandled_key_input(event: InputEvent) -> void:
	if stage == Stage.BATTLE:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_lab()
	elif stage in [Stage.ARRIVAL, Stage.AFTERMATH, Stage.FINISHED] and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()


func _arrive() -> void:
	if stage != Stage.WALK:
		return
	stage = Stage.ARRIVAL
	_page = 0
	hud.show_chapter(ARRIVAL[0], "Далее")


func _advance() -> void:
	match stage:
		Stage.ARRIVAL:
			_page += 1
			if _page < ARRIVAL.size():
				hud.show_chapter(ARRIVAL[_page], "К бою")
			else:
				_start_battle()
		Stage.AFTERMATH:
			_page += 1
			if _page < AFTERMATH.size():
				hud.show_chapter(AFTERMATH[_page], "На тропу")
			else:
				stage = Stage.EXIT
				world.direction = Vector2.ZERO
				world.returning = true
				world.walking = true
				hud.show_trail(true)
		Stage.FINISHED:
			_return_to_lab()


func _start_battle() -> void:
	stage = Stage.BATTLE
	hud.hide()
	viewport_box.hide()
	world.set_physics_process(false)
	duel = DUEL.instantiate()
	duel.battle_tempo = tempo
	duel.immortal = immortal
	duel.lab_requested.connect(_return_to_lab)
	duel.lake_won.connect(_leave_battle.call_deferred)
	add_child(duel)


func _leave_battle() -> void:
	if stage != Stage.BATTLE:
		return
	remove_child(duel)
	duel.queue_free()
	duel = null
	stage = Stage.AFTERMATH
	_page = 0
	viewport_box.show()
	world.set_physics_process(true)
	hud.show()
	hud.show_chapter(AFTERMATH[0], "Далее")


func _finish() -> void:
	stage = Stage.FINISHED
	hud.show_chapter("Впереди дорога в Светлогорье.", "В Battle Lab")


func _return_to_lab() -> void:
	if lab_requested.has_connections():
		lab_requested.emit()
	else:
		get_tree().change_scene_to_file("res://scenes/experiments/BattleLab.tscn")
