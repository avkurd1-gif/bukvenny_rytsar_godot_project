extends Control

enum Phase { MENU, INTRO, WORD, STRIKE, REVEAL, DEFENSE, HUNT, BETWEEN, VICTORY, DEFEAT }

const GameFront := preload("res://scripts/story/game_front.gd")
const KnightLighting := preload("res://scripts/experiments/knight_lighting/lighting_lab.gd")
const View := preload("res://scripts/battle_lab/lab_view.gd")
const Words := preload("res://scripts/battle_lab/lab_words.gd")
const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const Inkling := preload("res://scripts/battle_lab/inkling_duel.gd")
const Slovozhor := preload("res://scripts/battle_lab/slovozhor_duel.gd")
const Klyaksa := preload("res://scripts/battle_lab/klyaksa_duel.gd")
const Diorama := preload("res://scripts/experiments/klyaksa_diorama/diorama_duel.gd")
const ExitDuel := preload("res://scripts/experiments/brod_exit/exit_duel.gd")
const Forest := preload("res://scripts/experiments/forest/forest_trail.gd")
const FOREST_TRAIL := preload("res://scenes/experiments/ForestTrail.tscn")
const KLYAKSA_DUEL := preload("res://scenes/experiments/KlyaksaDuel.tscn")
const KLYAKSA_DIORAMA := preload("res://scenes/experiments/KlyaksaDiorama.tscn")
const BROD_WALK := preload("res://scenes/exploration/TikhiyBrodWalk.tscn")
const BlankComic := preload("res://scripts/battle_lab/blank_comic.gd")
const TavernComic := preload("res://scripts/experiments/brod_exit/tavern_comic.gd")
const BROD_EXIT_DUEL := preload("res://scenes/experiments/BrodExitDuel.tscn")
const INKLING_DUEL := preload("res://scenes/experiments/InklingDuel.tscn")
const WEBWEAVER_DUEL := preload("res://scenes/experiments/WebweaverDuel.tscn")
const PUTANIK_DIORAMA := preload("res://scenes/experiments/PutanikDiorama.tscn")
const LIBRARY_DIORAMA := preload("res://scenes/experiments/LibraryDiorama.tscn")
const PUTANIK_DUEL := preload("res://scenes/experiments/PutanikDuel.tscn")
const SLOVOZHOR_DUEL := preload("res://scenes/experiments/SlovozhorDioramaTest.tscn")
const DictionarySource := preload("res://scripts/word_manager.gd")
const BALANCE := "res://data/battle_lab/balance.json"
const SFX := {
	"select": preload("res://assets/battle_lab/sfx/select.wav"),
	"gold": preload("res://assets/battle_lab/sfx/gold.wav"),
	"ink": preload("res://assets/battle_lab/sfx/ink.wav"),
	"victory": preload("res://assets/battle_lab/sfx/victory.wav"),
}

@export var game_frontend := false

@onready var view: View = $View
@onready var audio: AudioStreamPlayer = $Audio

var front: GameFront
var config: Dictionary
var words := Words.new()
var forest: Forest
var inkling: Inkling
var slovozhor: Slovozhor
var walk_preview: Node3D
var lighting_preview: KnightLighting
var comic_preview: BlankComic
var question: Dictionary = {}
var phase := Phase.MENU
var enemy_index := 0
var enemy_hp := 0
var hero_hp := 0
var light := 0
var errors := 0
var control_errors := 0
var blocks := 0
var perfects := 0
var pattern := ""
var _start_hp := 0
var _start_light := 0
var _difficulty: Dictionary
var _force_pattern := ""
var _pattern_index := 0
var _sequential := false
var _hunt_mode := false
var _immortal := false
var _hitboxes := false
var _debug := false
var _power_selected := false
var _powered_strike := false
var _struck := false
var _elapsed := 0.0
var _round_miss := ""


func _ready() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string(BALANCE)) as Dictionary
	config["boss"] = JSON.parse_string(FileAccess.get_file_as_string(Boss.DATA)) as Dictionary
	config["slovozhor"] = JSON.parse_string(FileAccess.get_file_as_string(Slovozhor.DATA)) as Dictionary
	_refresh_words()
	var args := OS.get_cmdline_user_args()
	view.build(config, args.has("--battle-lab-legacy") or args.has("--battle-lab-mode=b"))
	if args.has("--battle-lab-boss=klyaksa"):
		view.select_boss()
	elif args.has("--battle-lab-boss=slovozhor"):
		view.select_slovozhor()
	elif args.has("--battle-lab-mode=b"):
		view.mode_pick.select(1)
	elif args.has("--battle-lab-inkling"):
		view.select_encounter(View.INKLING_INDEX)
	elif args.has("--battle-lab-webweaver"):
		view.select_encounter(View.WEBWEAVER_INDEX)
	elif args.has("--battle-lab-putanik"):
		view.select_encounter(View.PUTANIK_INDEX)
	view.start_requested.connect(start_run)
	view.inkling_requested.connect(start_inkling)
	view.webweaver_requested.connect(start_webweaver)
	view.library_diorama_requested.connect(start_library_diorama)
	view.putanik_diorama_requested.connect(start_putanik_diorama)
	view.putanik_requested.connect(start_putanik)
	view.slovozhor_requested.connect(start_slovozhor)
	view.boss_requested.connect(start_boss)
	view.diorama_requested.connect(start_diorama)
	view.diorama_camera_requested.connect(start_diorama_camera)
	view.miniature_lake_requested.connect(start_miniature_lake)
	view.knight_lighting_requested.connect(start_knight_lighting)
	view.boss_lighting_requested.connect(start_knight_lighting.bind(true))
	view.comic_requested.connect(start_route_comic)
	view.walk_requested.connect(start_route_walk)
	view.walk_camera_requested.connect(start_route_walk.bind(true))
	view.exit_duel_requested.connect(_start_exit_duel)
	view.exit_camera_requested.connect(_start_exit_duel.bind(true))
	view.forest_requested.connect(start_forest)
	view.answered.connect(answer)
	view.power_changed.connect(_toggle_power)
	view.restart_requested.connect(restart_enemy)
	view.next_requested.connect(next_enemy)
	view.menu_requested.connect(open_menu)
	view.quit_requested.connect(get_tree().quit)
	view.action_requested.connect(_advance_outcome)
	view.arena.hit.connect(_hit)
	view.arena.blocked.connect(_block)
	view.arena.completed.connect(_defense_completed)
	view.arena.volley_warned.connect(view.banner.warn_volley)
	view.arena.volley_fired.connect(view.banner.fire_volley)
	view.arena.rune_collected.connect(answer)
	get_window().size_changed.connect(_fit_window)
	_fit_window()
	if args.has("--battle-lab-forest"):
		view.select_boss()
		start_forest()
	elif args.has("--battle-lab-diorama"):
		view.select_boss()
		start_diorama_camera()
	elif args.has("--battle-lab-library"):
		start_library_diorama()
	elif args.has("--battle-lab-putanik-diorama"):
		start_putanik_diorama()
	elif args.has("--battle-lab-brod-walk"):
		start_route_walk()
	elif game_frontend or args.has("--story-game"):
		front = GameFront.new()
		add_child(front)
		front.setup(self)


func _fit_window() -> void:
	var window := get_window()
	var logical := Vector2i(480, 720) if window.size.x < window.size.y else Vector2i(960, 650)
	var aspect := Window.CONTENT_SCALE_ASPECT_EXPAND
	if is_instance_valid(walk_preview):
		logical = Vector2i(1920, 1080)
	elif is_instance_valid(forest):
		logical = Forest.VIEW_SIZE
		aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	elif is_instance_valid(inkling):
		logical = Inkling.VIEW_SIZE
		aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	elif is_instance_valid(slovozhor):
		logical = Slovozhor.VIEW_SIZE
		aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	if window.content_scale_aspect != aspect:
		window.content_scale_aspect = aspect
	if window.content_scale_size != logical:
		window.content_scale_size = logical


func start_inkling() -> void:
	_open_duel(INKLING_DUEL)


func start_webweaver() -> void:
	_open_duel(WEBWEAVER_DUEL)


func start_library_diorama() -> void:
	_open_duel(LIBRARY_DIORAMA)


func start_putanik() -> void:
	_open_duel(PUTANIK_DUEL)


func start_putanik_diorama() -> void:
	_open_duel(PUTANIK_DIORAMA)


func start_slovozhor(stage := -1) -> void:
	open_menu(false)
	view.hide()
	slovozhor = SLOVOZHOR_DUEL.instantiate()
	if is_instance_valid(front):
		slovozhor.custom_words = front.developer_word_pool()
	slovozhor.practice_phase = stage
	slovozhor.immortal = view.immortal_toggle.button_pressed
	slovozhor.lab_requested.connect(open_menu)
	add_child(slovozhor)
	slovozhor.arena.tempo = view.battle_tempo()
	_fit_window()


func _open_duel(scene: PackedScene, stage := -1, open_camera := false, miniature := false) -> void:
	open_menu(false)
	var wait_for_opening_frame := (miniature and stage < 0 or scene in [BROD_EXIT_DUEL, LIBRARY_DIORAMA, PUTANIK_DIORAMA]) and not open_camera
	if not wait_for_opening_frame:
		view.hide()
	inkling = scene.instantiate()
	if is_instance_valid(front):
		inkling.custom_words = front.developer_word_pool()
	if inkling is Klyaksa:
		inkling.practice_phase = stage
		inkling.battle_tempo = view.battle_tempo()
	if inkling is Diorama or inkling is ExitDuel:
		inkling.open_camera_first = open_camera
	if inkling is Diorama:
		inkling.miniature = miniature
	if wait_for_opening_frame:
		inkling.opening_frame_ready.connect(view.hide, CONNECT_ONE_SHOT)
	inkling.immortal = view.immortal_toggle.button_pressed
	inkling.lab_requested.connect(open_menu)
	add_child(inkling)
	inkling.arena.tempo = view.battle_tempo()
	_fit_window()


func _refresh_words() -> void:
	var source := DictionarySource.new()
	if not source.load_database():
		push_error("Battle Lab: не удалось загрузить базу слов.")
	var empty: Array[String] = []
	words.setup(source.get_words_for_letters(empty))


func start_run(index: int, difficulty: int, forced: String, sequential: bool, immortal: bool, hitboxes: bool, debug: bool, mode := 0) -> void:
	_refresh_words()
	open_menu(false)
	_fit_window()
	_difficulty = config["difficulties"][difficulty]
	_force_pattern = forced
	_sequential = sequential
	_immortal = immortal
	_hitboxes = hitboxes
	_debug = debug
	_hunt_mode = mode == 1
	errors = 0
	control_errors = 0
	blocks = 0
	perfects = 0
	hero_hp = int(config["hero"]["hp"])
	light = 0
	words.reset()
	_begin_enemy(index)


func _begin_enemy(index: int) -> void:
	enemy_index = index
	_start_hp = hero_hp
	_start_light = light
	restart_enemy()


func restart_enemy() -> void:
	if phase == Phase.MENU and _difficulty.is_empty():
		return
	view.arena.stop()
	hero_hp = _start_hp
	light = _start_light
	enemy_hp = int(_enemy()["hp"])
	_pattern_index = 0
	pattern = ""
	_round_miss = ""
	_enter(Phase.INTRO)
	view.show_battle(_debug)
	view.word_box.hide()
	view.next.visible = not _sequential and _has_next()
	view.banner.enemy_tint = Color(_enemy()["tint"])
	view.banner.set_animation("notice", 0.0)
	view.transition(0.0)
	view.status.text = "Кляксёныш заметил рыцаря."
	_refresh()


func start_boss(stage := -1) -> void:
	_open_duel(KLYAKSA_DUEL, stage)


func start_diorama(stage := -1) -> void:
	_open_duel(KLYAKSA_DIORAMA, stage)


func start_diorama_camera(stage := -1) -> void:
	_open_duel(KLYAKSA_DIORAMA, stage, true)


func start_miniature_lake(stage := -1) -> void:
	_open_duel(KLYAKSA_DIORAMA, stage, false, true)


func start_knight_lighting(inspect_boss := false) -> void:
	open_menu(false)
	view.hide()
	lighting_preview = KnightLighting.new()
	lighting_preview.inspect_boss = inspect_boss
	lighting_preview.theme = view.theme
	lighting_preview.back_requested.connect(open_menu, CONNECT_DEFERRED)
	add_child(lighting_preview)
	lighting_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func start_route_comic() -> void:
	_open_comic(BlankComic.new(), start_route_walk)


func _start_tavern_comic() -> void:
	var after := Callable(start_route_walk).bind(false, true)
	if is_instance_valid(front) and front.story_active:
		after = front.advance_to.bind(3)
	_open_comic(TavernComic.new(), after)


func _open_comic(panel: BlankComic, advance: Callable) -> void:
	open_menu(false)
	view.hide()
	comic_preview = panel
	comic_preview.continued.connect(advance, CONNECT_DEFERRED)
	comic_preview.lab_requested.connect(open_menu, CONNECT_DEFERRED)
	comic_preview.fullscreen_requested.connect(view._toggle_fullscreen)
	add_child(comic_preview)


func start_route_walk(preview := false, after_tavern := false) -> void:
	open_menu(false)
	view.hide()
	walk_preview = BROD_WALK.instantiate()
	walk_preview.open_camera_first = preview
	walk_preview.after_tavern = after_tavern
	if is_instance_valid(front) and front.story_active:
		walk_preview.tavern_reached.connect(front.advance_to.bind(2), CONNECT_DEFERRED)
		walk_preview.exit_reached.connect(front.advance_to.bind(4), CONNECT_DEFERRED)
	else:
		walk_preview.tavern_reached.connect(_start_tavern_comic, CONNECT_DEFERRED)
		walk_preview.exit_reached.connect(_start_exit_duel, CONNECT_DEFERRED)
	walk_preview.lab_requested.connect(open_menu, CONNECT_DEFERRED)
	walk_preview.fullscreen_requested.connect(view._toggle_fullscreen)
	_fit_window()
	add_child(walk_preview)


func _start_exit_duel(preview := false) -> void:
	_open_duel(BROD_EXIT_DUEL, -1, preview)
	if is_instance_valid(front) and front.story_active:
		var duel := inkling as ExitDuel
		duel.story_victory.connect(front.record_forest)
		duel.story_continue = front.advance_to.bind(5)


func start_forest() -> void:
	open_menu(false)
	view.hide()
	forest = FOREST_TRAIL.instantiate()
	forest.tempo = view.battle_tempo()
	forest.immortal = view.immortal_toggle.button_pressed
	forest.lab_requested.connect(open_menu)
	add_child(forest)
	_fit_window()


func next_enemy() -> void:
	if phase == Phase.MENU or not _has_next() or (_sequential and phase != Phase.VICTORY):
		return
	_force_pattern = ""
	if not _sequential:
		hero_hp = int(config["hero"]["hp"])
		light = 0
	_begin_enemy(enemy_index + 1)


func open_menu(show_front := true) -> void:
	if is_instance_valid(lighting_preview):
		remove_child(lighting_preview)
		lighting_preview.queue_free()
		lighting_preview = null
	if is_instance_valid(comic_preview):
		remove_child(comic_preview)
		comic_preview.queue_free()
		comic_preview = null
	if is_instance_valid(walk_preview):
		get_tree().paused = false
		remove_child(walk_preview)
		walk_preview.queue_free()
		walk_preview = null
	if is_instance_valid(forest):
		remove_child(forest)
		forest.queue_free()
		forest = null
	if is_instance_valid(inkling):
		remove_child(inkling)
		inkling.queue_free()
		inkling = null
	if is_instance_valid(slovozhor):
		remove_child(slovozhor)
		slovozhor.queue_free()
		slovozhor = null
	view.arena.stop()
	audio.stop()
	_enter(Phase.MENU)
	_fit_window()
	view.show_menu()
	view.show()
	if show_front and is_instance_valid(front):
		front.show_return_menu()


func _show_word() -> void:
	question = words.next()
	_power_selected = false
	_round_miss = ""
	view.banner.set_animation("", 0.0)
	if _hunt_mode:
		_begin_arena(question["options"])
	else:
		_enter(Phase.WORD)
		view.question(question, light, int(config["light"]["powered_cost"]))
	_refresh()


func _toggle_power(enabled: bool) -> void:
	_power_selected = enabled


func answer(letter: String) -> void:
	if phase not in [Phase.WORD, Phase.HUNT] or not question["options"].has(letter):
		return
	_cue("select")
	if not words.record(letter, question):
		if phase == Phase.HUNT:
			_begin_arena(question["options"])
			view.hunt_power.set_pressed_no_signal(_power_selected)
		view.update_question(question, words.entered)
		return
	var correct: bool = words.entered == question["answers"]
	if correct:
		var cost := int(config["light"]["powered_cost"])
		_powered_strike = _power_selected and light >= cost
		if _powered_strike:
			light -= cost
		_gain(int(config["light"]["correct_gain"]))
		_struck = false
		_enter(Phase.STRIKE)
		view.banner.set_animation("strike", 0.0, _powered_strike)
	else:
		errors += 1
		_round_miss = question["fullWord"]
		_powered_strike = false
		_enter(Phase.REVEAL)
	view.reveal(question, correct, _powered_strike)
	_refresh()


func _begin_arena(letters: Array = []) -> void:
	var available: Array = _enemy()["patterns"]
	pattern = _force_pattern if available.has(_force_pattern) else available[_pattern_index % available.size()]
	_pattern_index += 1
	var definition: Dictionary = config["patterns"][pattern]
	var duration := float(_enemy()["duration"])
	_enter(Phase.DEFENSE if letters.is_empty() else Phase.HUNT)
	view.banner.set_animation("defense", 0.0)
	if letters.is_empty():
		view.defense(definition["name"])
	else:
		view.hunt_question(question)
	view.arena.tempo = view.battle_tempo()
	view.arena.start(config, definition, _difficulty, duration, _hitboxes, letters, _pattern_index == 1)
	_cue("ink")
	_refresh()


func _hit(damage: int) -> void:
	if phase not in [Phase.DEFENSE, Phase.HUNT]:
		return
	control_errors += 1
	if not _immortal:
		hero_hp = maxi(0, hero_hp - damage)
	if hero_hp == 0:
		view.arena.stop()
		_enter(Phase.DEFEAT)
		view.banner.set_animation("", 0.0)
		view.outcome("Поражение", "Орфографических ошибок: %s · попаданий: %s" % [errors, control_errors], false)
	_refresh()


func _block() -> void:
	blocks += 1
	_gain(int(config["shield"]["light_per_block"]))
	_cue("select")
	_refresh()


func _defense_completed(perfect: bool) -> void:
	if perfect:
		perfects += 1
		_gain(int(config["light"]["perfect_gain"]))
	if phase == Phase.DEFENSE:
		_enter(Phase.BETWEEN)
		view.arena.stop()
		view.status.text = "Безупречная защита" if perfect else "Контратака закончилась"
	_refresh()


func _victory() -> void:
	_enter(Phase.VICTORY)
	view.banner.set_animation("victory", 0.0)
	_cue("victory")
	view.outcome("Победа", "Орфографических ошибок: %s · попаданий: %s · блоков: %s" % [errors, control_errors, blocks], _has_next())
	_refresh()


func _advance_outcome() -> void:
	if phase == Phase.VICTORY and _has_next():
		next_enemy()
	elif phase in [Phase.VICTORY, Phase.DEFEAT]:
		open_menu()


func _physics_process(delta: float) -> void:
	if phase == Phase.MENU:
		return
	_elapsed += delta
	var timing: Dictionary = config["timing"]
	match phase:
		Phase.INTRO:
			var progress := _elapsed / float(timing["intro"])
			view.banner.set_animation("notice", progress)
			view.transition(progress)
			if _elapsed >= float(timing["intro"]):
				_show_word()
		Phase.STRIKE:
			var duration := float(timing["strike"])
			var impact := float(timing["impact"])
			view.banner.set_animation("strike", _elapsed / duration, _powered_strike, impact / duration)
			if not _struck and _elapsed >= impact:
				_struck = true
				var key := "powered_damage" if _powered_strike else "sword_damage"
				enemy_hp = maxi(0, enemy_hp - int(config["hero"][key]))
				_cue("gold")
				_refresh()
			if _elapsed >= duration:
				if enemy_hp == 0:
					_victory()
				elif _hunt_mode:
					_show_word()
				else:
					_begin_arena()
		Phase.REVEAL:
			if _elapsed >= float(timing["wrong_answer"]):
				if _hunt_mode:
					_show_word()
				else:
					_begin_arena()
		Phase.DEFENSE, Phase.HUNT:
			view.arena.advance(delta, view.direction(), view.guard_held())
			if phase in [Phase.DEFENSE, Phase.HUNT]:
				view.banner.defense_time = view.arena.elapsed
			if phase == Phase.DEFENSE:
				var remaining := view.arena.time_left()
				var feedback := (" · " + _round_miss) if not _round_miss.is_empty() and _elapsed < 2.0 else ""
				var patterns: Dictionary = config["patterns"]
				view.status.text = "%s · %.1f с%s" % [patterns[pattern]["name"], remaining, feedback]
			_refresh_debug()
		Phase.BETWEEN:
			if _elapsed >= float(timing["between"]):
				_show_word()
		Phase.VICTORY:
			view.banner.set_animation("victory", _elapsed / .70)


func _refresh() -> void:
	view.vitals(hero_hp, enemy_hp, int(_enemy()["hp"]), light, int(config["light"]["capacity"]), _enemy()["name"])
	_refresh_debug()


func _refresh_debug() -> void:
	if not _debug:
		return
	var block_stats := " · блоки %s" % blocks
	view.debug_text.text = "%s · %s · %s снарядов · %s луж\nОрфография %s · попадания %s%s · чистые фазы %s · к повтору %s" % [
		Phase.keys()[phase], pattern if not pattern.is_empty() else "—", view.arena.bullets.size(), view.arena.puddles.size(),
		errors, control_errors, block_stats, perfects, words.reviews.size(),
	]


func _enter(next_phase: Phase) -> void:
	phase = next_phase
	_elapsed = 0.0


func _gain(amount: int) -> void:
	light = mini(int(config["light"]["capacity"]), light + amount)


func _enemy() -> Dictionary:
	return config["enemies"][enemy_index]


func _has_next() -> bool:
	return enemy_index + 1 < config["enemies"].size()


func _cue(key: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	audio.stream = SFX[key]
	audio.play()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		view._toggle_fullscreen()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE and phase != Phase.MENU:
		open_menu()
	elif phase == Phase.WORD:
		if event.keycode >= KEY_1 and event.keycode <= KEY_6:
			var index: int = event.keycode - KEY_1
			if index < question["options"].size():
				answer(question["options"][index])
		elif event.unicode != 0:
			answer(String.chr(event.unicode).to_upper())
