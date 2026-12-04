extends Control

signal lab_requested
signal battle_words_finished(victory: bool, hero_hp: int, enemy_hp: int)

const Arena := preload("res://scripts/battle_lab/slovozhor_arena.gd")
const HUD := preload("res://scripts/battle_lab/slovozhor_hud.gd")
const Intro := preload("res://scripts/battle_lab/lab_duel_intro.gd")
const Art := preload("res://scripts/battle_lab/slovozhor_art.gd")
const Ruins := preload("res://scripts/battle_lab/slovozhor_ruins_attacks.gd")
const Letters := preload("res://scripts/battle_lab/slovozhor_letters.gd")
const Words := preload("res://scripts/battle_lab/lab_words.gd")
const Source := preload("res://scripts/word_manager.gd")
const DATA := "res://data/battle_lab/slovozhor.json"
const VIEW_SIZE := Vector2i(1024, 576)
const SELECT := preload("res://assets/battle_lab/sfx/select.wav")
const SHIELD := preload("res://assets/battle_lab/sfx/lake-impact.wav")
const BOLT := preload("res://assets/battle_lab/sfx/ember.wav")
const DECOY := preload("res://assets/battle_lab/sfx/ink.wav")
const GOLD := preload("res://assets/battle_lab/sfx/gold.wav")
const WIN := preload("res://assets/battle_lab/sfx/victory.wav")
const SHOT_TIME := 1.07
const EPILOGUE := [
	["Последняя книга", "Среди обломков рыцарь замечает тонкий фиолетовый луч. Под камнями лежит огромная раскрытая книга.\n«Вот где они остались…»"],
	["Освобождение слов", "Золотая буква на щите разгорается. Свет переходит на меч. Рыцарь вонзает клинок в книгу, и украденные слова вырываются на свободу."],
]

enum State { INTRO, CHOOSE, REVEAL, DODGE, PREVIEW, EXTRACT, SCATTER, COLLECT, STRIKE, SHIFT, COLLAPSE, EPILOGUE, WON, LOST }

@export_range(-1, 2) var practice_phase := -1
@export var layout_seed := -1
@onready var arena: Arena = $Arena
@onready var hud: HUD = $HUD
@onready var audio: AudioStreamPlayer = $Audio
@onready var impact: AudioStreamPlayer = $Impact

var config: Dictionary
var words := Words.new()
var letters := Letters.new()
var intro := Intro.new()
var state := State.INTRO
var phase := 0
var phase_words := 0
var solved := 0
var health := 100
var boss_health := 0
var mistakes := 0
var hits := 0
var immortal := false
var question: Dictionary
var _settings: Dictionary
var _timing: Dictionary
var _random := RandomNumberGenerator.new()
var _time := 0.0
var _pickup_resume_at := 0.0
var _strike_landed := false
var _round_number := 0
var _attack_count := 0
var _attack_taught := false
var _practice_credit := 0
var _epilogue_index := 0


func _ready() -> void:
	get_window().content_scale_size = VIEW_SIZE
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	config = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_timing = config["timing"]
	var lab: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/battle_lab/balance.json"))
	_settings = {"arena": config["arena"], "hero": config["hero"], "shield": lab["shield"], "timing": lab["timing"]}
	var source := Source.new()
	source.load_database()
	var initials: Array[String] = []
	var dictionary := source.get_words_for_letters(initials)
	var word_settings: Dictionary = lab["words"].duplicate(true)
	var extra: Array = config["extra_words"]
	word_settings["opening"] = extra.front()
	for task: Dictionary in extra:
		word_settings["pool"].append(String(task["fullWord"]).to_lower())
	dictionary.append_array(extra)
	words.setup(word_settings, dictionary)
	arena.letter_round = letters
	hud.build()
	hud.answered.connect(answer)
	hud.restarted.connect(restart)
	hud.lab_requested.connect(_return_to_lab)
	hud.epilogue_advanced.connect(_advance_epilogue)
	arena.hit.connect(_hit)
	arena.completed.connect(_wave_complete)
	arena.first_attack_announced.connect(_teach_attack)
	arena.ruins_impact.connect(_ruins_impact)
	add_child(intro)
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.shield_contact.connect(_play.bind(impact, SHIELD))
	intro.black_reached.connect(_reveal_arena)
	intro.finished.connect(_ask)
	restart()


func restart() -> void:
	if layout_seed >= 0:
		_random.seed = layout_seed
	else:
		_random.randomize()
	words.reset()
	phase = maxi(0, practice_phase)
	phase_words = 0
	solved = 0
	mistakes = 0
	hits = 0
	_round_number = 0
	_attack_count = 0
	_attack_taught = false
	_epilogue_index = 0
	_practice_credit = 0
	for index: int in phase:
		_practice_credit += int(config["words_per_phase"][index])
	health = int(config["hero"]["hp"])
	boss_health = _hp_for_words()
	letters.pickups.clear()
	arena.reset_view(_settings)
	arena.reset_rubble(_random.seed)
	arena.set_armor(_armor_loss(), false)
	arena.clear_word_fx()
	hud.hide_epilogue()
	hud.hide_template()
	hud.show_for_intro()
	_refresh()
	if practice_phase >= 0:
		_reveal_arena()
		_ask()
	else:
		arena.hide()
		hud.hide()
		_enter(State.INTRO)
		intro.play(Intro.Place.RUINS)


func _reveal_arena() -> void:
	arena.spawn_progress = 1.0
	arena.show()
	hud.show()


func _physics_process(delta: float) -> void:
	_time += delta
	match state:
		State.REVEAL:
			if _time >= float(_timing["reveal"]):
				_counterattack()
		State.DODGE:
			arena.step_wave(delta, hud.direction())
			if state == State.DODGE:
				hud.set_wave_time(arena.time_left())
		State.PREVIEW:
			if _time >= float(_timing["read"]):
				_extract()
		State.EXTRACT:
			arena.gesture_progress = _fraction("extract")
			if arena.gesture_progress >= 1.0:
				_scatter()
		State.SCATTER:
			arena.scatter_progress = _fraction("scatter")
			arena.gesture_progress = arena.scatter_progress
			if arena.scatter_progress >= 1.0:
				arena.gesture = Art.Gesture.IDLE
				hud.allow_collection("Подбери недостающую букву" if phase == 1 else "Собери слово в любом порядке")
				_enter(State.COLLECT)
				_start_attack()
		State.COLLECT:
			arena.step_wave(delta, hud.direction())
			if state == State.COLLECT:
				_collect_at_knight()
		State.STRIKE:
			_strike()
		State.SHIFT:
			arena.gesture_progress = _fraction("transition")
			if arena.gesture_progress >= 1.0:
				_ask()
		State.COLLAPSE:
			arena.gesture_progress = _fraction("collapse")
			if arena.gesture_progress >= 1.0:
				if practice_phase >= 0:
					_finish(true)
				else:
					_show_epilogue()


func answer(letter: String) -> void:
	if state != State.CHOOSE or not question["options"].has(letter):
		return
	_play(audio, SELECT)
	var correct: String = question["answers"][0]
	if letter == correct:
		letters.slots[letters.missing_index] = letter
		hud.reveal_choice(letters.slots, letters.missing_index)
		_complete_word()
	else:
		mistakes += 1
		words.remember(question)
		var corrected := letters.slots.duplicate()
		corrected[letters.missing_index] = correct
		hud.reveal_choice(corrected, letters.missing_index, float(_timing["reveal"]))
		_enter(State.REVEAL)


func _ask() -> void:
	arena.stop()
	arena.clear_word_fx()
	arena.walk = Vector2.ZERO
	question = words.next(_round_number == 0)
	_round_number += 1
	letters.show_word(question)
	if phase == 0:
		hud.present_choice(letters.slots, question["options"])
		_enter(State.CHOOSE)
	else:
		hud.present_template(letters.slots, "Запомни слово" if phase == 2 else "Запомни пропуск")
		_enter(State.PREVIEW)


func _extract() -> void:
	var points := PackedVector2Array()
	var glyphs: Array[String] = []
	if phase == 1:
		points.append(hud.slot_point(letters.missing_index))
		glyphs.append("")
	else:
		for slot: int in letters.template.size():
			points.append(hud.slot_point(slot))
			glyphs.append(letters.template[slot])
	letters.extract(phase == 2)
	hud.sync_slots(letters.slots)
	arena.begin_extraction(points, glyphs, phase == 2)
	_enter(State.EXTRACT)


func _scatter() -> void:
	letters.scatter(question, phase == 2, arena.bounds, arena.knight.position, _random)
	arena.gesture = Art.Gesture.SCATTER
	arena.gesture_progress = 0.0
	arena.scatter_progress = 0.0
	_play(audio, BOLT)
	_enter(State.SCATTER)


func _collect_at_knight() -> void:
	if state != State.COLLECT:
		return
	if _pickup_resume_at > 0.0:
		if _time < _pickup_resume_at:
			arena.decoy_progress = 1.0 - (_pickup_resume_at - _time) / float(_timing["decoy_recovery"])
			return
		_pickup_resume_at = 0.0
		arena.decoy_progress = 1.0
		hud.restore_collection_hint()
	var item := letters.collect(arena.knight.position, arena.knight.radius)
	if item.is_empty():
		return
	var slot: int = item["slot"]
	if slot < 0:
		mistakes += 1
		_pickup_resume_at = _time + float(_timing["decoy_recovery"])
		arena.break_decoy(item)
		hud.show_pickup_pause()
		_play(impact, DECOY)
		return
	arena.pickup_feedback(item, hud.slot_point(slot))
	_play(audio, SELECT)
	hud.sync_slots(letters.slots, slot)
	if letters.is_complete():
		_complete_word()


func _complete_word() -> void:
	phase_words += 1
	solved += 1
	letters.pickups.clear()
	arena.stop()
	arena.walk = Vector2.ZERO
	arena.gesture = Art.Gesture.IDLE
	hud.show_settle()
	_strike_landed = false
	arena.prepare_spell()
	_refresh()
	_enter(State.STRIKE)


func _strike() -> void:
	arena.spell_progress = _time / SHOT_TIME
	if not _strike_landed and _time >= SHOT_TIME * Arena.SHOT_HIT:
		_strike_landed = true
		boss_health = _hp_for_words()
		arena.flare = 1.0
		arena.set_armor(_armor_loss(), true)
		_play(impact, GOLD)
		_refresh()
	if _time < SHOT_TIME:
		return
	arena.spell_progress = -1.0
	if phase == 0:
		_counterattack()
	elif phase_words == _goal():
		_end_phase()
	else:
		_ask()


func _end_phase() -> void:
	if phase == 2:
		arena.gesture = Art.Gesture.DOWN
		arena.gesture_progress = 0.0
		hud.show_interlude("Последнее слово восстановлено", "")
		_play(audio, WIN)
		_enter(State.COLLAPSE)
	elif practice_phase >= 0:
		_finish(true)
	else:
		phase += 1
		phase_words = 0
		_round_number = 0
		_attack_count = 0
		_attack_taught = false
		arena.gesture = Art.Gesture.SHIFT
		arena.gesture_progress = 0.0
		var title := String(config["phases"][phase]["name"])
		hud.show_interlude(title, "Словожор вытаскивает пропущенную букву" if phase == 1 else "Словожор похищает все буквы")
		_refresh()
		_enter(State.SHIFT)


func _counterattack() -> void:
	hud.show_defense()
	_enter(State.DODGE)
	_start_attack()


func _start_attack() -> void:
	arena.begin_pattern(_settings, config["phases"][phase], not _attack_taught)
	_attack_count += 1


func _wave_complete(_clean: bool) -> void:
	if state == State.DODGE:
		if phase_words == _goal():
			_end_phase()
		else:
			_ask()
	elif state == State.COLLECT:
		_start_attack()


func _teach_attack(kind: String) -> void:
	_attack_taught = true
	match kind:
		Ruins.SLAB: hud.show_attack_hint("Когда тень замрёт, выйди из-под плиты")
		Ruins.RIFT: hud.show_attack_hint("Ищи проход между волнами камней")
		Ruins.PALM: hud.show_attack_hint("Два удара. Сместись после каждого замаха")


func _ruins_impact(kind: String) -> void:
	hud.clear_attack_hint()
	_play(audio, BOLT if kind == Ruins.PALM else SHIELD)


func _hit(damage: int) -> void:
	if state not in [State.DODGE, State.COLLECT]:
		return
	hits += 1
	if not immortal:
		health = maxi(0, health - damage)
	arena.hurt = 1.0
	_refresh()
	if health == 0:
		_finish(false)


func _show_epilogue() -> void:
	var card: Array = EPILOGUE[_epilogue_index]
	hud.show_epilogue(card[0], card[1], _epilogue_index == EPILOGUE.size() - 1)
	_enter(State.EPILOGUE)


func _advance_epilogue() -> void:
	if state != State.EPILOGUE:
		return
	_epilogue_index += 1
	if _epilogue_index < EPILOGUE.size():
		_show_epilogue()
	else:
		_finish(true)


func _finish(won: bool) -> void:
	if state in [State.WON, State.LOST]:
		return
	arena.stop()
	arena.walk = Vector2.ZERO
	letters.pickups.clear()
	hud.hide_template()
	hud.hide_epilogue()
	var title := "Словожор повержен" if practice_phase < 0 else "Фаза пройдена"
	var total := _total_words() if practice_phase < 0 else _goal()
	hud.show_result(title if won else "Поражение", solved, total, mistakes, hits)
	_enter(State.WON if won else State.LOST)
	if practice_phase < 0:
		battle_words_finished.emit(won, health, boss_health)


func _return_to_lab() -> void:
	if lab_requested.has_connections():
		lab_requested.emit()
	else:
		get_tree().change_scene_to_file("res://scenes/experiments/BattleLab.tscn")


func _refresh() -> void:
	hud.refresh_boss(health, int(config["hero"]["hp"]), boss_health, int(config["boss_hp"]),
		phase, phase_words, _goal(), config["phases"][phase]["name"])


func _enter(next: State) -> void:
	state = next
	_time = 0.0
	_pickup_resume_at = 0.0
	arena.decoy_progress = 1.0


func _fraction(key: String) -> float:
	return clampf(_time / float(_timing[key]), 0.0, 1.0)


func _goal() -> int:
	return int(config["words_per_phase"][phase])


func _total_words() -> int:
	var count := 0
	for goal: float in config["words_per_phase"]:
		count += int(goal)
	return count


func _hp_for_words() -> int:
	return roundi(float(config["boss_hp"]) * (1.0 - _armor_loss()))


func _armor_loss() -> float:
	return float(solved + _practice_credit) / _total_words()


func _play(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if DisplayServer.get_name() != "headless":
		player.stream = stream
		player.play()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_return_to_lab()
