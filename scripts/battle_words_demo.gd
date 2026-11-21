extends Control


signal answer_resolved(
	is_correct: bool,
	full_word: String
)

signal battle_words_finished(
	victory: bool,
	hero_hp: int,
	enemy_hp: int
)


# ============================================================
# БАЛАНС БОЯ
# ============================================================

const HERO_MAX_HP: int = 100
const ENEMY_MAX_HP: int = 60

const HERO_DAMAGE: int = 20
const ENEMY_DAMAGE: int = 20


# ============================================================
# УЗЛЫ СЦЕНЫ
# ============================================================

@onready var hero_hp_bar: ProgressBar = \
	$Center/Quiz/HeroHPBar

@onready var enemy_hp_bar: ProgressBar = \
	$Center/Quiz/EnemyHPBar

@onready var progress_label: Label = \
	$Center/Quiz/ProgressLabel

@onready var word_label: Label = \
	$Center/Quiz/WordContent/WordLabel

@onready var options_container: HBoxContainer = \
	$Center/Quiz/WordContent/OptionsContainer

@onready var feedback_label: Label = \
	$Center/Quiz/WordContent/FeedbackLabel

@onready var next_button: Button = \
	$Center/Quiz/WordContent/NextButton

@onready var result_label: Label = \
	$Center/Quiz/ResultLabel


# ============================================================
# СЛОВАРЬ
# ============================================================

var word_manager: WordManager = WordManager.new()

var allowed_initial_letters: Array[String] = []


# ============================================================
# ПУЛ СЛОВ
# ============================================================

var battle_word_pool: Array = []

var word_pool_index: int = 0

var current_question: Dictionary = {}


# ============================================================
# СОСТОЯНИЕ БОЯ
# ============================================================

var entered_letters: Array[String] = []

var question_locked: bool = false

var battle_finished: bool = false

var total_words_played: int = 0

var correct_answers: int = 0


# ============================================================
# HP
# ============================================================

var hero_hp: int = HERO_MAX_HP

var enemy_hp: int = ENEMY_MAX_HP


# ============================================================
# ЗАПУСК СЦЕНЫ
# ============================================================

func _ready() -> void:

	next_button.pressed.connect(
		_on_next_pressed
	)

	var loaded: bool = (
		word_manager.load_database()
	)

	if not loaded:

		word_label.text = (
			"Ошибка словаря:\n"
			+ word_manager.last_error
		)

		feedback_label.text = (
			"Проверь Output внизу Godot."
		)

		next_button.hide()

		return

	start_word_battle()


# ============================================================
# НАЧАЛО БОЯ
# ============================================================

func start_word_battle() -> void:

	hero_hp = HERO_MAX_HP
	enemy_hp = ENEMY_MAX_HP

	total_words_played = 0
	correct_answers = 0

	word_pool_index = 0

	battle_finished = false
	question_locked = false

	current_question = {}

	result_label.hide()

	$Center/Quiz/WordContent.show()

	_setup_hp_bars()

	_create_battle_word_pool()

	_show_next_question()


# ============================================================
# НАСТРОЙКА ПОЛОСОК HP
# ============================================================

func _setup_hp_bars() -> void:

	hero_hp_bar.min_value = 0
	hero_hp_bar.max_value = HERO_MAX_HP
	hero_hp_bar.value = hero_hp

	enemy_hp_bar.min_value = 0
	enemy_hp_bar.max_value = ENEMY_MAX_HP
	enemy_hp_bar.value = enemy_hp

	hero_hp_bar.show_percentage = true
	enemy_hp_bar.show_percentage = true


# ============================================================
# ОБНОВЛЯЕМ ПОЛОСКИ HP
# ============================================================

func _update_hp_bars() -> void:

	hero_hp_bar.value = hero_hp

	enemy_hp_bar.value = enemy_hp


# ============================================================
# СОЗДАЁМ ПУЛ СЛОВ
# ============================================================

func _create_battle_word_pool() -> void:

	battle_word_pool = (
		word_manager.get_words_for_letters(
			allowed_initial_letters
		)
	)

	battle_word_pool = (
		battle_word_pool.duplicate(true)
	)

	battle_word_pool.shuffle()

	word_pool_index = 0


# ============================================================
# ПОКАЗЫВАЕМ СЛЕДУЮЩЕЕ СЛОВО
# ============================================================

func _show_next_question() -> void:

	if battle_finished:
		return


	if enemy_hp <= 0:

		_finish_battle(
			true
		)

		return


	if hero_hp <= 0:

		_finish_battle(
			false
		)

		return


	if word_pool_index >= \
	battle_word_pool.size():

		_create_battle_word_pool()


	if battle_word_pool.is_empty():

		word_label.text = (
			"В словаре нет подходящих слов."
		)

		next_button.hide()

		return


	current_question = (
		battle_word_pool[
			word_pool_index
		] as Dictionary
	)

	word_pool_index += 1

	entered_letters.clear()

	question_locked = false


	progress_label.text = (
		"Слово %d"
		% [
			total_words_played + 1
		]
	)


	feedback_label.text = ""

	next_button.disabled = true

	next_button.hide()


	_update_word_display()

	_create_option_buttons()


# ============================================================
# СОЗДАЁМ КНОПКИ БУКВ
# ============================================================

func _create_option_buttons() -> void:

	for child: Node \
	in options_container.get_children():

		child.queue_free()


	var raw_options: Variant = (
		current_question.get(
			"options",
			[]
		)
	)


	var options: Array = []


	if raw_options is Array:

		options = (
			(raw_options as Array).duplicate()
		)


	options.shuffle()


	for option_value: Variant in options:

		var letter: String = str(
			option_value
		)

		var button: Button = Button.new()

		button.text = (
			letter.to_upper()
		)

		button.custom_minimum_size = Vector2(
			84,
			64
		)

		button.pressed.connect(
			_on_letter_pressed.bind(
				letter
			)
		)

		options_container.add_child(
			button
		)


# ============================================================
# НАЖАЛИ БУКВУ
# ============================================================

func _on_letter_pressed(
	letter: String
) -> void:

	if battle_finished:
		return

	if question_locked:
		return


	var raw_answers: Variant = (
		current_question.get(
			"answers",
			[]
		)
	)


	var answers: Array = []


	if raw_answers is Array:

		answers = (
			raw_answers as Array
		)


	if entered_letters.size() >= \
	answers.size():

		return


	entered_letters.append(
		letter
	)


	_update_word_display()


	if entered_letters.size() == \
	answers.size():

		_check_answer()


# ============================================================
# ОБНОВЛЯЕМ СЛОВО
# ============================================================

func _update_word_display() -> void:

	var pattern: String = str(
		current_question.get(
			"word",
			""
		)
	)


	var output: String = ""

	var blank_index: int = 0


	for character: String in pattern:

		if character == "_":

			if blank_index < \
			entered_letters.size():

				output += (
					entered_letters[
						blank_index
					].to_upper()
				)

			else:

				output += "_"

			blank_index += 1

		else:

			output += (
				character.to_upper()
			)

		output += " "


	word_label.text = (
		output.strip_edges()
	)


# ============================================================
# ПРОВЕРКА ОТВЕТА
# ============================================================

func _check_answer() -> void:

	question_locked = true


	var raw_answers: Variant = (
		current_question.get(
			"answers",
			[]
		)
	)


	var answers: Array = []


	if raw_answers is Array:

		answers = (
			raw_answers as Array
		)


	var correct: bool = (
		entered_letters.size()
		==
		answers.size()
	)


	if correct:

		for i: int in range(
			answers.size()
		):

			var correct_letter: String = str(
				answers[i]
			)

			if entered_letters[i] != \
			correct_letter:

				correct = false

				break


	for child: Node \
	in options_container.get_children():

		if child is Button:

			var button: Button = (
				child as Button
			)

			button.disabled = true


	total_words_played += 1


	# ========================================================
	# ПРАВИЛЬНО
	# ========================================================

	if correct:

		correct_answers += 1

		enemy_hp -= HERO_DAMAGE

		if enemy_hp < 0:
			enemy_hp = 0

		feedback_label.text = (
			"Правильно!\n"
			+ "Враг получает "
			+ str(HERO_DAMAGE)
			+ " урона."
		)


	# ========================================================
	# НЕПРАВИЛЬНО
	# ========================================================

	else:

		hero_hp -= ENEMY_DAMAGE

		if hero_hp < 0:
			hero_hp = 0


		var full_word: String = str(
			current_question.get(
				"fullWord",
				""
			)
		)


		feedback_label.text = (
			"Неправильно.\n"
			+ "Правильный ответ: "
			+ full_word
			+ "\n"
			+ "Герой получает "
			+ str(ENEMY_DAMAGE)
			+ " урона."
		)


	# Обновляем настоящие полоски.
	_update_hp_bars()


	var answer_word: String = str(
		current_question.get(
			"fullWord",
			""
		)
	)


	answer_resolved.emit(
		correct,
		answer_word
	)


	progress_label.text = (
		"Слово %d"
		% [
			total_words_played
		]
	)


	# ========================================================
	# БОЙ ЗАКАНЧИВАЕТСЯ ТОЛЬКО ПРИ 0 HP
	# ========================================================

	if enemy_hp <= 0:

		_finish_battle(
			true
		)

		return


	if hero_hp <= 0:

		_finish_battle(
			false
		)

		return


	next_button.disabled = false

	next_button.show()


# ============================================================
# СЛЕДУЮЩЕЕ СЛОВО
# ============================================================

func _on_next_pressed() -> void:

	if battle_finished:
		return

	_show_next_question()


# ============================================================
# КОНЕЦ БОЯ
# ============================================================

func _finish_battle(
	victory: bool
) -> void:

	if battle_finished:
		return


	battle_finished = true
	question_locked = true


	_update_hp_bars()


	$Center/Quiz/WordContent.hide()


	if victory:

		result_label.text = (
			"ПОБЕДА!\n"
			+ "Правильных ответов: "
			+ str(correct_answers)
			+ " из "
			+ str(total_words_played)
			+ "\n"
			+ "HP героя: "
			+ str(hero_hp)
		)


	else:

		result_label.text = (
			"ПОРАЖЕНИЕ\n"
			+ "Правильных ответов: "
			+ str(correct_answers)
			+ " из "
			+ str(total_words_played)
			+ "\n"
			+ "HP врага: "
			+ str(enemy_hp)
		)


	result_label.show()


	battle_words_finished.emit(
		victory,
		hero_hp,
		enemy_hp
	)
