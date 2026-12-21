extends Control

const StudyLog := preload("res://scripts/story/study_log.gd")

signal lab_requested

const Arena := preload("res://scripts/battle_lab/inkling_arena.gd")
const HUD := preload("res://scripts/battle_lab/inkling_hud.gd")
const Intro := preload("res://scripts/battle_lab/lab_duel_intro.gd")
const Words := preload("res://scripts/battle_lab/lab_words.gd")
const Source := preload("res://scripts/word_manager.gd")
const DATA := "res://data/battle_lab/inkling_duel.json"
const WEB_DATA := "res://data/battle_lab/webweaver_duel.json"
const PUTANIK_DATA := "res://data/battle_lab/putanik_duel.json"
const SHOT := preload("res://assets/battle_lab/sfx/gold.wav")
const FIRE := preload("res://assets/battle_lab/sfx/ink.wav")
const WEB := preload("res://assets/battle_lab/sfx/web.wav")
const SHIELD_CLANG := preload("res://assets/battle_lab/sfx/lake-impact.wav")
const WIN := preload("res://assets/battle_lab/sfx/victory.wav")
const SELECT := preload("res://assets/battle_lab/sfx/select.wav")

enum State { INTRO, WORD, SHOT, REVEAL, DODGE, SETTLE, WON, LOST, ENEMY_DEFEAT }

const VIEW_SIZE := Vector2i(1024, 576)
const SHOT_TIME := 1.18
const IMPACT_TIME := SHOT_TIME * Arena.SHOT_HIT

@export var location: Intro.Place = Intro.Place.TAVERN

@onready var arena: Arena = $Arena
@onready var hud: HUD = $HUD
@onready var audio: AudioStreamPlayer = $Audio
@onready var impact: AudioStreamPlayer = $Impact

var state := State.INTRO
var config: Dictionary
var words := Words.new()
var question: Dictionary
var health := 100
var correct := 0
var mistakes := 0
var hits := 0
var custom_words: Array = []
var immortal := false
var phase_index := 0
var intro: Intro
var _settings: Dictionary
var _wave_index := 0
var _state_time := 0.0
var _struck := false
var _last_fire := -1.0


func _ready() -> void:
	var window := get_window()
	window.content_scale_size = VIEW_SIZE
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var lab_config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/battle_lab/balance.json"))
	config = _load_config(lab_config)
	_settings = {"arena": config["arena"], "hero": config["hero"], "shield": lab_config["shield"], "timing": lab_config["timing"]}
	var source := Source.new()
	source.load_database()
	var available: Array[String] = []
	words.setup(source.get_words_for_letters(available) if custom_words.is_empty() else custom_words)
	hud.build()
	hud.answered.connect(answer)
	hud.restarted.connect(restart)
	hud.lab_requested.connect(_return_to_lab)
	arena.hit.connect(_hit)
	arena.completed.connect(_wave_complete)
	arena.volley_fired.connect(_volley_fired)
	intro = Intro.new()
	add_child(intro)
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.shield_contact.connect(_play.bind(impact, SHIELD_CLANG))
	intro.black_reached.connect(_reveal_arena)
	intro.finished.connect(_ask)
	restart()


func _load_config(_lab_config: Dictionary) -> Dictionary:
	var path: String = {Intro.Place.LIBRARY: WEB_DATA, Intro.Place.CELLAR: PUTANIK_DATA}.get(location, DATA)
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func restart() -> void:
	if not is_node_ready():
		return
	words.reset()
	health = int(config["hero"]["hp"])
	correct = 0
	mistakes = 0
	hits = 0
	phase_index = 0
	_wave_index = 0
	arena.reset_view(_settings)
	arena.hide()
	hud.hide()
	hud.show_for_intro()
	_enter(State.INTRO)
	_refresh()
	intro.play(location)


func _reveal_arena() -> void:
	arena.spawn_progress = 1.0
	arena.show()
	hud.show()


func _return_to_lab() -> void:
	if lab_requested.has_connections():
		lab_requested.emit()
	else:
		get_tree().change_scene_to_file("res://scenes/experiments/BattleLab.tscn")


func _physics_process(delta: float) -> void:
	if config.is_empty():
		return
	_state_time += delta
	match state:
		State.SHOT:
			arena.spell_progress = _state_time / SHOT_TIME
			if _state_time >= IMPACT_TIME and not _struck:
				_struck = true
				arena.flare = 1.0
				_play(impact, SHOT)
				_strike_landed()
			if _state_time >= SHOT_TIME:
				arena.spell_progress = -1.0
				_finish_strike()
		State.REVEAL:
			if _state_time >= 1.25:
				_begin_wave()
		State.DODGE:
			arena.step_wave(delta, hud.direction())
			if state == State.DODGE:
				hud.set_wave_time(arena.time_left())
		State.SETTLE:
			if _state_time >= 0.44:
				_ask()
		State.ENEMY_DEFEAT:
			arena.defeat_progress = minf(_state_time / float(config["defeat_time"]), 1.0)
			if arena.defeat_progress >= 1.0:
				_won()


func _strike_landed() -> void:
	pass


func _finish_strike() -> void:
	if correct >= _total_words():
		_begin_enemy_defeat()
	else:
		_begin_wave()


func answer(letter: String) -> void:
	if state != State.WORD or not question["options"].has(letter):
		return
	_play(audio, SELECT)
	if not words.record(letter, question):
		hud.update_word(question, words.entered)
		return
	StudyLog.record(question, words.entered == question["answers"])
	if words.entered == question["answers"]:
		correct += 1
		_struck = false
		arena.prepare_spell()
		hud.show_answer(question, true)
		_enter(State.SHOT)
	else:
		mistakes += 1
		hud.show_answer(question, false)
		_enter(State.REVEAL)
	_refresh()


func speed_multiplier() -> float:
	return 1.0 + correct * float(config["speed_per_answer"])


func _begin_wave() -> void:
	var phase_data: Dictionary = config["phases"][phase_index]
	var patterns: Array = phase_data["patterns"]
	var attack: Dictionary = patterns[_wave_index % patterns.size()]
	_start_wave(attack.merged(phase_data.get("attack_settings", {}), true), float(phase_data["duration"]))


func _start_wave(attack: Dictionary, seconds: float) -> void:
	var first_wave := _wave_index == 0
	_wave_index += 1
	var standing := arena.knight.position
	arena.start(_settings, attack, {"speed": speed_multiplier()}, seconds, false, [], first_wave)
	arena.knight.position = standing
	_last_fire = -1.0
	hud.show_defense()
	_enter(State.DODGE)
	_refresh()


func _volley_fired(at: float) -> void:
	if at - _last_fire > 0.25:
		_play(audio, WEB if location == Intro.Place.LIBRARY else FIRE)
		_last_fire = at


func _hit(damage: int) -> void:
	if state != State.DODGE:
		return
	if not immortal:
		health = maxi(0, health - damage)
	hits += 1
	arena.hurt = 1.0
	_refresh()
	if health == 0:
		arena.stop()
		arena.walk = Vector2.ZERO
		hud.show_result("Поражение", correct, _total_words(), mistakes, hits)
		_enter(State.LOST)


func _wave_complete(_perfect: bool) -> void:
	if state != State.DODGE:
		return
	arena.stop()
	arena.walk = Vector2.ZERO
	hud.show_settle()
	_enter(State.SETTLE)


func _ask() -> void:
	var per_phase := int(config["words_per_phase"])
	var next_phase := mini(floori(correct / float(per_phase)), config["phases"].size() - 1)
	if next_phase != phase_index:
		phase_index = next_phase
		_wave_index = 0
	_show_next_word()


func _show_next_word() -> void:
	question = words.next()
	hud.show_word(question)
	_enter(State.WORD)
	_refresh()


func _begin_enemy_defeat() -> void:
	arena.stop()
	arena.walk = Vector2.ZERO
	arena.defeat_progress = 0.0
	hud.show_for_intro()
	_enter(State.ENEMY_DEFEAT)


func _won() -> void:
	_play(audio, WIN)
	hud.show_result(config.get("victory", "Кляксёныш повержен"), correct, _total_words(), mistakes, hits)
	_enter(State.WON)


func _total_words() -> int:
	return int(config["words_per_phase"]) * config["phases"].size()


func _refresh() -> void:
	var phase_data: Dictionary = config["phases"][phase_index]
	var per_phase := int(config["words_per_phase"])
	hud.refresh(health, correct, _total_words(), phase_index, mini(per_phase, correct - phase_index * per_phase), phase_data["name"])


func _enter(next: State) -> void:
	if next in [State.WON,State.LOST] and state not in [State.WON,State.LOST]:
		StudyLog.battle(next == State.WON)
	state = next
	_state_time = 0.0


func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if DisplayServer.get_name() != "headless":
		player.stream = stream
		player.play()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_return_to_lab()
		return
	if state != State.WORD:
		return
	if event.keycode >= KEY_1 and event.keycode < KEY_1 + question["options"].size():
		answer(question["options"][event.keycode - KEY_1])
	elif event.unicode:
		answer(String.chr(event.unicode).to_upper())
