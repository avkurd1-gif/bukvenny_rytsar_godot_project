extends Control

signal lab_requested
signal story_finished

enum Stage { WALK, ARRIVAL, BATTLE, AFTERMATH, EXIT, FINISHED }

const World := preload("res://scripts/experiments/forest/forest_world.gd")
const HUD := preload("res://scripts/experiments/forest/forest_hud.gd")
const RenderResolution := preload("res://scripts/experiments/render_resolution.gd")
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

@onready var viewport_box: TextureRect = $ViewportBox
@onready var world_view: SubViewport = $ViewportBox/Viewport
@onready var world: World = $ViewportBox/Viewport/Forest
@onready var hud: HUD = $HUD

var story_location := ""
var _peaceful := false
var stage := Stage.WALK
var duel: Klyaksa
var tempo := 1.0
var immortal := false
var _page := 0


func _enter_tree() -> void:
	get_node("ViewportBox/Viewport/Forest").story_location = story_location


func _ready() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	get_window().content_scale_size = VIEW_SIZE
	viewport_box.texture = world_view.get_texture()
	get_window().size_changed.connect(_fit_render_target)
	_fit_render_target()
	hud.build()
	hud.show_trail(false)
	if not story_location.is_empty():
		hud.set_story_goal(
			"Светлогорье" if story_location == "town" else "Опушка Тихого Брода",
			"Найди дом отца Миры за рыночной площадью" if story_location == "town" else "Иди по лесной тропе к поляне"
		)
	hud.continued.connect(_advance)
	hud.destination_pressed.connect(_enter_father_house)
	hud.lab_requested.connect(_return_to_lab)
	world.shore_reached.connect(_arrive)
	world.trail_left.connect(_finish)


func _fit_render_target() -> void:
	if not is_inside_tree():
		return
	world_view.size = RenderResolution.fit(get_window().size)


func _physics_process(_delta: float) -> void:
	if stage in [Stage.WALK, Stage.EXIT]:
		world.direction = hud.direction()
	if story_location == "forest" and not _peaceful and world.hero.position.z < -17.0:
		_peaceful = true
		hud.set_story_goal("Лесная тропа", "Дойди до поляны, чтобы остановиться с Мирой")
	if story_location == "town" and stage == Stage.WALK:
		if world.at_father_door():
			hud.set_destination("Войти в дом отца Миры   [E]", true)
		elif world.hero.position.z < World.FATHER_DOOR + 4.3:
			hud.set_destination("Дом отца Миры · подойди к двери за вывеской")
		else:
			hud.set_destination("")


func _unhandled_key_input(event: InputEvent) -> void:
	if stage == Stage.BATTLE:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_lab()
	elif story_location == "town" and stage == Stage.WALK and event is InputEventKey \
			and event.pressed and not event.echo and event.physical_keycode in [KEY_E, KEY_ENTER]:
		_enter_father_house()
	elif stage in [Stage.ARRIVAL, Stage.AFTERMATH, Stage.FINISHED] and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()


func _enter_father_house() -> void:
	if story_location != "town" or stage != Stage.WALK or not world.at_father_door():
		return
	world.walking = false
	world.hero.stop()
	hud.set_destination("")
	_arrive()


func _arrive() -> void:
	if stage != Stage.WALK:
		return
	if not story_location.is_empty():
		stage = Stage.FINISHED
		story_finished.emit()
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
