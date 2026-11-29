extends Control

# ============================================================
# ОСНОВНОЙ БОЙ ИГРЫ «БУКВЕННЫЙ РЫЦАРЬ»
# Этот скрипт подключается к корневому узлу Battle.tscn.
# Шкалы HP — ProgressBar; PNG-рамки — дочерние NinePatchRect.
# Панель задания редактируется в QuizPanel.tscn.
# ============================================================

signal answer_resolved(is_correct: bool, full_word: String)
signal battle_words_finished(victory: bool, hero_hp: int, enemy_hp: int)

const BROD_ENEMY_COUNT: int = 3

const HERO_MAX_HP: int = 100
const ENEMY_MAX_HP: int = 60
const HERO_DAMAGE: int = 20
const ENEMY_DAMAGE: int = 20

const MAP_SCENE_PATH: String = "res://scenes/map/WorldMap.tscn"

var word_manager: WordManager = WordManager.new()

# Пустой список означает, что используются все слова из словаря.
# Позже здесь можно указать, например, ["к"] для этапа на букву К.
var allowed_initial_letters: Array[String] = []

var brod_battle := false
var brod_enemy := 1
var enemy_start_position := Vector2.ZERO

var hero_hp: int = HERO_MAX_HP
var enemy_hp: int = ENEMY_MAX_HP
var total_words_played: int = 0
var correct_answers: int = 0

var battle_word_pool: Array = []
var word_pool_index: int = 0
var current_question: Dictionary = {}
var entered_letters: Array[String] = []
var question_locked: bool = false
var battle_finished: bool = false

var hero_sprite: AnimatedSprite2D = null
var enemy_sprite: AnimatedSprite2D = null

var hud_root: Control = null
var hero_hp_bar: ProgressBar = null
var enemy_hp_bar: ProgressBar = null
var hero_hp_tween: Tween = null
var enemy_hp_tween: Tween = null
var stage_label: Label = null
var word_label: Label = null
var colored_word_label: RichTextLabel = null
var options_container: HBoxContainer = null
var feedback_label: Label = null
var next_button: Button = null
var quiz_panel: Control = null
var outcome_panel: PanelContainer = null
var outcome_title: Label = null
var outcome_text: Label = null
var return_button: Button = null
var retry_button: Button = null


func _ready() -> void:
	_find_character_sprites()
	brod_battle = GameState.selected_stage == 1
	if brod_battle:
		$CharacterLayer/Slovoed.hide()
		$CharacterLayer/Klaksyonok.show()
		if enemy_sprite != null:
			enemy_start_position = enemy_sprite.position
	_hide_old_hp_images()
	_connect_scene_hp_bars()
	_build_hud()
	_connect_hud_buttons()
	_update_hp_bars(false)

	var loaded: bool = word_manager.load_database()
	if not loaded:
		_show_loading_error(word_manager.last_error)
		return

	_start_battle()


# ============================================================
# ПЕРСОНАЖИ И АНИМАЦИИ
# Ищем спрайты внутри CharacterLayer по именам Knight и Klaksyonok.
# Если нужная анимация отсутствует, игра всё равно продолжит бой.
# ============================================================

func _find_character_sprites() -> void:
	var character_layer: Node = get_node_or_null("CharacterLayer")
	if character_layer == null:
		push_warning("В Battle.tscn не найден узел CharacterLayer.")
		return

	var hero_names: Array[String] = ["knight", "hero", "рыцарь"]
	var enemy_names: Array[String] = ["klaksyonok", "enemy", "кляксёнок", "кляксёныш"]

	var hero_node: Node = _find_named_descendant(character_layer, hero_names)
	var enemy_node: Node = _find_named_descendant(character_layer, enemy_names)

	if hero_node != null:
		hero_sprite = _find_sprite_descendant(hero_node)
	if enemy_node != null:
		enemy_sprite = _find_sprite_descendant(enemy_node)

	if hero_sprite == null:
		push_warning("Не найден AnimatedSprite2D героя. HP и викторина будут работать, но анимации героя не запустятся.")
	if enemy_sprite == null:
		push_warning("Не найден AnimatedSprite2D врага Кляксёнка. HP и викторина будут работать, но анимации врага не запустятся.")


func _find_named_descendant(root: Node, accepted_names: Array[String]) -> Node:
	if str(root.name).to_lower() in accepted_names:
		return root

	for child: Node in root.get_children():
		var found: Node = _find_named_descendant(child, accepted_names)
		if found != null:
			return found

	return null


func _find_sprite_descendant(root: Node) -> AnimatedSprite2D:
	if root is AnimatedSprite2D:
		return root as AnimatedSprite2D

	for child: Node in root.get_children():
		var found: AnimatedSprite2D = _find_sprite_descendant(child)
		if found != null:
			return found

	return null


func _play_sprite_animation(sprite: AnimatedSprite2D, requested_animation: String) -> bool:
	if sprite == null or not is_instance_valid(sprite):
		return false
	if sprite.sprite_frames == null:
		return false

	for animation_name: String in sprite.sprite_frames.get_animation_names():
		if animation_name.to_lower() == requested_animation.to_lower():
			sprite.play(animation_name)
			return true

	return false


# Запускаем разовую анимацию и ждём её реального завершения.
# Это важно: количество кадров и FPS могут быть разными у рыцаря и Кляксёнка.
# В отличие от таймера, сигнал animation_finished сработает на последнем кадре.
func _play_action_and_wait(sprite: AnimatedSprite2D, requested_animation: String) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	if sprite.sprite_frames == null:
		return

	var actual_name: String = ""
	for animation_name: String in sprite.sprite_frames.get_animation_names():
		if animation_name.to_lower() == requested_animation.to_lower():
			actual_name = animation_name
			break

	if actual_name.is_empty():
		return
	if sprite.sprite_frames.get_frame_count(actual_name) == 0:
		return

	# Attack / Hit / Defeat / Victory должны проигрываться один раз.
	# Отключаем зацикливание даже если оно случайно включено в редакторе.
	sprite.sprite_frames.set_animation_loop(actual_name, false)

	# Начинаем с первого кадра, а не с места предыдущего воспроизведения.
	sprite.stop()
	sprite.play(actual_name)
	sprite.set_frame_and_progress(0, 0.0)

	# Дождаться ПОСЛЕДНЕГО кадра, независимо от FPS и числа кадров.
	await sprite.animation_finished


func _play_idle_animations() -> void:
	_play_sprite_animation(hero_sprite, "idle")
	_play_sprite_animation(enemy_sprite, "idle")


# ============================================================
# СОЗДАНИЕ ИНТЕРФЕЙСА
# Панель создаётся внутри узла HUD в Battle.tscn.
# ============================================================

func _build_hud() -> void:
	var hud: Control = get_node_or_null("HUD") as Control
	if hud == null:
		push_error("В Battle.tscn не найден узел HUD. Добавь Control с именем HUD в корень Battle.")
		return

	hud_root = Control.new()
	hud_root.name = "MainBattleHUD"
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# HUD перекрывает QuizPanel по порядку отрисовки, но не должен перехватывать клики.
	# Его дочерние кнопки экрана победы/поражения остаются интерактивными.
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_root)

	# HP-шкалы теперь уже существуют в Battle.tscn, здесь не создаются.

	stage_label = _make_label(
		"StageLabel", "ЭТАП 1 • БОЙ", 0.38, 0.022, 0.62, 0.070, 22
	)
	stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.68))

	# Панель задания теперь находится в отдельной сцене и доступна для
	# перемещения мышкой в редакторе Godot.
	quiz_panel = hud.get_node_or_null("QuizPanel") as Control
	if quiz_panel == null:
		# Запасной вариант, если сцену ещё не добавили вручную.
		var quiz_scene: PackedScene = load("res://scenes/battle/QuizPanel.tscn") as PackedScene
		if quiz_scene != null:
			quiz_panel = quiz_scene.instantiate() as Control
			hud.add_child(quiz_panel)
			push_warning("Добавь QuizPanel.tscn дочерним узлом HUD в Battle.tscn, чтобы перемещать рамку мышкой в редакторе.")
	if quiz_panel == null:
		push_error("Не удалось создать QuizPanel. Проверь res://scenes/battle/QuizPanel.tscn")
		return

	var quiz_content: Control = quiz_panel.get_node_or_null("QuizContent") as Control
	if quiz_content == null:
		push_error("В QuizPanel не найден QuizContent.")
		return
	# Все элементы задания теперь существуют в QuizPanel.tscn.
	# Их размеры, позиции и шрифты задаются в редакторе Godot.
	word_label = quiz_content.get_node_or_null("WordLabel") as Label
	options_container = quiz_content.get_node_or_null("OptionsContainer") as HBoxContainer
	feedback_label = quiz_content.get_node_or_null("FeedbackLabel") as Label
	next_button = quiz_content.get_node_or_null("NextButton") as Button
	if word_label == null or options_container == null or feedback_label == null or next_button == null:
		push_error("В QuizPanel.tscn отсутствуют элементы задания. Установи новую сцену из архива.")
		return
	_configure_next_button_art()
	_setup_colored_word_label()

	# Панель результата появляется только при завершении боя.
	outcome_panel = PanelContainer.new()
	outcome_panel.name = "OutcomePanel"
	_set_anchors(outcome_panel, 0.30, 0.30, 0.70, 0.70)
	outcome_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.035, 0.02, 0.08, 0.98), Color(0.85, 0.67, 0.30, 1.0))
	)
	hud_root.add_child(outcome_panel)
	outcome_panel.hide()

	var outcome_box: VBoxContainer = VBoxContainer.new()
	outcome_box.name = "OutcomeBox"
	outcome_box.add_theme_constant_override("separation", 14)
	outcome_panel.add_child(outcome_box)

	outcome_title = Label.new()
	outcome_title.name = "OutcomeTitle"
	outcome_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outcome_title.add_theme_font_size_override("font_size", 34)
	outcome_box.add_child(outcome_title)

	outcome_text = Label.new()
	outcome_text.name = "OutcomeText"
	outcome_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outcome_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outcome_text.add_theme_font_size_override("font_size", 20)
	outcome_box.add_child(outcome_text)

	var outcome_buttons: HBoxContainer = HBoxContainer.new()
	outcome_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	outcome_buttons.add_theme_constant_override("separation", 12)
	outcome_box.add_child(outcome_buttons)

	retry_button = Button.new()
	retry_button.name = "RetryButton"
	retry_button.text = "ЕЩЁ РАЗ"
	retry_button.custom_minimum_size = Vector2(150, 48)
	outcome_buttons.add_child(retry_button)

	return_button = Button.new()
	return_button.name = "ReturnButton"
	return_button.text = "НА КАРТУ"
	return_button.custom_minimum_size = Vector2(150, 48)
	outcome_buttons.add_child(return_button)


func _make_label(
	control_name: String,
	label_text: String,
	left_anchor: float,
	top_anchor: float,
	right_anchor: float,
	bottom_anchor: float,
	font_size: int
) -> Label:
	var label: Label = Label.new()
	label.name = control_name
	label.text = label_text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	_set_anchors(label, left_anchor, top_anchor, right_anchor, bottom_anchor)
	hud_root.add_child(label)
	return label


# В Battle.tscn старые декоративные Sprite2D могут находиться ВНУТРИ HUD.
# Прячем их перед созданием новых рамок, не удаляя из сцены.
# Ищем также в корне для совместимости с прежней структурой.
func _hide_old_hp_images() -> void:
	var old_names: Array[String] = ["HeroHpBar", "EnemyHpBar", "HPReferences"]
	var hud: Node = get_node_or_null("HUD")
	if hud != null:
		for node_name: String in old_names:
			var old_hud_node: CanvasItem = hud.get_node_or_null(node_name) as CanvasItem
			if old_hud_node != null:
				old_hud_node.hide()
	for node_name: String in old_names:
		var old_root_node: CanvasItem = get_node_or_null(node_name) as CanvasItem
		if old_root_node != null:
			old_root_node.hide()
	# Если образцы вложены глубже, например HUD/HPReferences,
	# скрываем и сам контейнер с образцами.
	if hud != null:
		var references_node: CanvasItem = hud.get_node_or_null("HPReferences") as CanvasItem
		if references_node != null:
			references_node.hide()


# Подключаем ProgressBar из редактора. Цвет Fill, размер и PNG-рамки НЕ трогаем.
func _connect_scene_hp_bars() -> void:
	hero_hp_bar = get_node_or_null("HUD/HeroHealthBar") as ProgressBar
	enemy_hp_bar = get_node_or_null("HUD/EnemyHealthBar") as ProgressBar
	if hero_hp_bar == null:
		push_error("Создай HUD/HeroHealthBar (ProgressBar) в Battle.tscn")
	else:
		hero_hp_bar.min_value = 0.0
		hero_hp_bar.max_value = float(HERO_MAX_HP)
		hero_hp_bar.value = float(hero_hp)
	if enemy_hp_bar == null:
		push_error("Создай HUD/EnemyHealthBar (ProgressBar) в Battle.tscn")
	else:
		enemy_hp_bar.min_value = 0.0
		enemy_hp_bar.max_value = float(ENEMY_MAX_HP)
		enemy_hp_bar.value = float(enemy_hp)


func _make_panel_style(background_color: Color, border_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 18.0
	style.content_margin_top = 12.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 12.0
	return style


func _set_anchors(
	control: Control,
	left_anchor: float,
	top_anchor: float,
	right_anchor: float,
	bottom_anchor: float
) -> void:
	control.anchor_left = left_anchor
	control.anchor_top = top_anchor
	control.anchor_right = right_anchor
	control.anchor_bottom = bottom_anchor
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


func _connect_hud_buttons() -> void:
	if next_button != null:
		next_button.pressed.connect(_on_next_pressed)
	if retry_button != null:
		retry_button.pressed.connect(_on_retry_pressed)
	if return_button != null:
		return_button.pressed.connect(_on_return_to_map_pressed)


# ============================================================
# ОСНОВНОЙ ЦИКЛ БОЯ
# В одном бою слова не повторяются, пока не закончится пул.
# Бой завершается только если HP героя или врага достигает 0.
# ============================================================

func _start_battle() -> void:
	brod_enemy = 1
	return_button.text = "НА КАРТУ"
	retry_button.show()
	if brod_battle and enemy_sprite != null:
		enemy_sprite.position = enemy_start_position
		enemy_sprite.modulate.a = 1.0
	hero_hp = HERO_MAX_HP
	enemy_hp = ENEMY_MAX_HP
	total_words_played = 0
	correct_answers = 0
	word_pool_index = 0
	current_question.clear()
	entered_letters.clear()
	question_locked = false
	battle_finished = false

	quiz_panel.show()
	outcome_panel.hide()
	_update_hp_bars(false)
	_update_stage_label()
	_create_battle_word_pool()
	_play_idle_animations()

	if battle_word_pool.is_empty():
		_show_loading_error("В словаре нет слов для боя.")
		return

	_show_next_question()


func _create_battle_word_pool() -> void:
	battle_word_pool = word_manager.get_words_for_letters(allowed_initial_letters)
	battle_word_pool = battle_word_pool.duplicate(true)
	battle_word_pool.shuffle()
	word_pool_index = 0
	print("Слов в пуле основного боя: ", battle_word_pool.size())


func _show_next_question() -> void:
	if battle_finished:
		return

	if enemy_hp <= 0:
		await _handle_enemy_defeat()
		return
	if hero_hp <= 0:
		await _finish_battle(false)
		return

	# Только после использования всего словаря начинаем новый перемешанный круг.
	if word_pool_index >= battle_word_pool.size():
		_create_battle_word_pool()

	if battle_word_pool.is_empty():
		_show_loading_error("Не удалось получить слова из словаря.")
		return

	current_question = battle_word_pool[word_pool_index] as Dictionary
	word_pool_index += 1
	entered_letters.clear()
	question_locked = false

	_update_stage_label()
	_update_colored_word(false)
	feedback_label.text = ""
	next_button.disabled = true
	next_button.hide()
	_create_option_buttons()


# Изображение кнопки перехода к следующему слову.
@export_file("*.png") var next_button_texture_path: String = "res://references/ButtonNext.png"


func _configure_next_button_art() -> void:
	if next_button == null:
		return
	if next_button_texture_path.is_empty() or not ResourceLoader.exists(next_button_texture_path):
		# Изображение ещё не добавлено: обычная кнопка остаётся рабочей.
		return
	var texture: Texture2D = load(next_button_texture_path) as Texture2D
	if texture == null:
		return
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = texture
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		next_button.add_theme_stylebox_override(state, style)
	next_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	next_button.text = ""
	# Размер и позиция NextButton остаются заданными в QuizPanel.tscn.


func _create_option_buttons() -> void:
	for child: Node in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()

	var raw_options: Variant = current_question.get("options", [])
	var options: Array = []
	if raw_options is Array:
		options = (raw_options as Array).duplicate()
	options.shuffle()

	# Шаблон кнопки находится в сцене и редактируется в Инспекторе.
	var template: Button = quiz_panel.get_node_or_null("QuizContent/AnswerButtonTemplate") as Button
	for option_value: Variant in options:
		var letter: String = str(option_value)
		var button: Button
		if template != null:
			button = template.duplicate() as Button
			button.show()
		else:
			button = Button.new()
			button.custom_minimum_size = Vector2(78, 58)
			button.add_theme_font_size_override("font_size", 25)
		button.name = "Answer_" + str(options_container.get_child_count() + 1)
		button.text = letter.to_upper()
		button.pressed.connect(_on_letter_pressed.bind(letter))
		options_container.add_child(button)


func _on_letter_pressed(letter: String) -> void:
	if battle_finished or question_locked:
		return

	var raw_answers: Variant = current_question.get("answers", [])
	var answers: Array = []
	if raw_answers is Array:
		answers = raw_answers as Array

	if answers.is_empty():
		feedback_label.text = "У этого задания не заданы пропуски. Пропусти его кнопкой ниже."
		question_locked = true
		next_button.disabled = false
		next_button.show()
		return

	if entered_letters.size() >= answers.size():
		return

	# Одна и та же буква может понадобиться несколько раз.
	# Поэтому не блокируем кнопку после нажатия: каждое нажатие
	# заполняет следующий пропуск. Лимит проверяется выше.
	entered_letters.append(letter)
	_update_colored_word(false)

	if entered_letters.size() == answers.size():
		await _check_answer()


# Цветное отображение поверх WordLabel без замены пользовательской сцены.
# Исходный Label остаётся редактируемым в QuizPanel.tscn.
# Отдельный RichTextLabel нужен только для окрашивания вставленных букв.
# Обычные буквы не получают цветных тегов и наследуют цвет WordLabel.
func _setup_colored_word_label() -> void:
	if word_label == null:
		return
	colored_word_label = RichTextLabel.new()
	colored_word_label.name = "ColoredWordOverlay"
	word_label.add_child(colored_word_label)
	colored_word_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	colored_word_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colored_word_label.bbcode_enabled = true
	colored_word_label.scroll_active = false
	colored_word_label.fit_content = false
	colored_word_label.horizontal_alignment = word_label.horizontal_alignment
	colored_word_label.vertical_alignment = word_label.vertical_alignment
	colored_word_label.autowrap_mode = word_label.autowrap_mode
	colored_word_label.add_theme_font_override("normal_font", word_label.get_theme_font("font"))
	colored_word_label.add_theme_font_size_override("normal_font_size", word_label.get_theme_font_size("font_size"))
	colored_word_label.add_theme_color_override("default_color", word_label.get_theme_color("font_color"))
	word_label.text = ""


func _update_colored_word(show_results: bool) -> void:
	if word_label == null:
		return
	var pattern: String = str(current_question.get("word", ""))
	if colored_word_label == null:
		word_label.text = _format_word(pattern)
		return

	var raw_answers: Variant = current_question.get("answers", [])
	var answers: Array = raw_answers as Array if raw_answers is Array else []
	var pieces: PackedStringArray = PackedStringArray()
	var blank_index: int = 0

	for character: String in pattern:
		var visible_letter: String = character.to_upper()
		if character == "_":
			visible_letter = "_"
			if blank_index < entered_letters.size():
				visible_letter = str(entered_letters[blank_index]).to_upper()
				if show_results and blank_index < answers.size():
					var expected: String = str(answers[blank_index]).to_upper()
					var result_color: String = "#F1C66C" if visible_letter == expected else "#EF6868"
					visible_letter = "[color=%s]%s[/color]" % [result_color, visible_letter]
			blank_index += 1
		pieces.append(visible_letter)

	# Никакой общей окраски слова: BBCode только вокруг введённых букв.
	colored_word_label.text = " ".join(pieces)


func _format_word(pattern: String) -> String:
	var output: String = ""
	var blank_index: int = 0

	for character: String in pattern:
		if character == "_":
			if blank_index < entered_letters.size():
				output += entered_letters[blank_index].to_upper()
			else:
				output += "_"
			blank_index += 1
		else:
			output += character.to_upper()
		output += " "

	return output.strip_edges()


func _check_answer() -> void:
	if question_locked or battle_finished:
		return

	var raw_answers: Variant = current_question.get("answers", [])
	var answers: Array = []
	if raw_answers is Array:
		answers = raw_answers as Array

	var correct: bool = entered_letters.size() == answers.size()
	if correct:
		for i: int in range(answers.size()):
			if entered_letters[i].to_lower() != str(answers[i]).to_lower():
				correct = false
				break

	question_locked = true
	_set_option_buttons_disabled(true)
	# Меняем цвет только ВСТАВЛЕННЫХ букв; исходные буквы слова не трогаем.
	# Кнопки вариантов сохраняют Normal / Hover / Pressed из редактора.
	_update_colored_word(true)
	if correct:
		feedback_label.text = ""
	else:
		# Показываем верное написание только при ошибке.
		# Исходное слово с красными ошибочными буквами остаётся на месте.
		var correct_word: String = str(current_question.get("fullWord", "")).strip_edges()
		if correct_word.is_empty():
			# Запасной вариант: собираем слово из шаблона и правильных букв.
			var answer_index: int = 0
			for character: String in str(current_question.get("word", "")):
				if character == "_" and answer_index < answers.size():
					correct_word += str(answers[answer_index])
					answer_index += 1
				else:
					correct_word += character
		feedback_label.text = "Правильно:\n " + correct_word.to_upper()
		feedback_label.show()
		feedback_label.add_theme_color_override("font_color", Color("#F1C66C"))
	total_words_played += 1

	# Сразу считаем урон и запускаем уменьшение ProgressBar.
	# Это не зависит от того, завершатся ли анимации attack / hit.
	if correct:
		correct_answers += 1
		enemy_hp = maxi(enemy_hp - HERO_DAMAGE, 0)
	else:
		hero_hp = maxi(hero_hp - ENEMY_DAMAGE, 0)

	_update_hp_bars(true)
	print("HP после ответа: герой = ", hero_hp, ", враг = ", enemy_hp)
	answer_resolved.emit(correct, str(current_question.get("fullWord", "")))

	# Анимации атаки и попадания по-прежнему идут последовательно.
	await _play_combat_sequence(correct)

	if enemy_hp <= 0:
		await _handle_enemy_defeat()
		return
	if hero_hp <= 0:
		await _finish_battle(false)
		return

	_play_idle_animations()
	next_button.disabled = false
	next_button.show()


func _play_combat_sequence(hero_attacks: bool) -> void:
	var attacker: AnimatedSprite2D = hero_sprite if hero_attacks else enemy_sprite
	var target: AnimatedSprite2D = enemy_sprite if hero_attacks else hero_sprite

	# Сначала атакующий полностью проигрывает attack.
	# Только после сигнала animation_finished запускаем hit у второго персонажа.
	await _play_action_and_wait(attacker, "attack")
	if battle_finished or not is_inside_tree():
		return
	# После атаки возвращаем первого персонажа в ожидание.
	# Иначе он может застыть на последнем кадре атаки.
	_play_sprite_animation(attacker, "idle")
	await _play_action_and_wait(target, "hit")
	if battle_finished or not is_inside_tree():
		return
	_play_sprite_animation(target, "idle")


func _set_option_buttons_disabled(disabled: bool) -> void:
	# Не используем Button.disabled: он включает стиль Disabled и
	# визуально сбрасывает созданные пользователем текстуры.
	# Ввод блокирует question_locked, а mouse_filter запрещает клики.
	for child: Node in options_container.get_children():
		if child is Button:
			var letter_button: Button = child as Button
			letter_button.disabled = false
			letter_button.mouse_filter = Control.MOUSE_FILTER_IGNORE if disabled else Control.MOUSE_FILTER_STOP


# Плавное уменьшение HP после удара. При старте боя выставляем сразу.
func _update_hp_bars(animate: bool = true) -> void:
	if hero_hp_tween != null and hero_hp_tween.is_running():
		hero_hp_tween.kill()
	if enemy_hp_tween != null and enemy_hp_tween.is_running():
		enemy_hp_tween.kill()
	if hero_hp_bar != null:
		if animate:
			hero_hp_tween = create_tween()
			hero_hp_tween.tween_property(hero_hp_bar, "value", float(hero_hp), 0.45)
		else:
			hero_hp_bar.value = float(hero_hp)
	if enemy_hp_bar != null:
		if animate:
			enemy_hp_tween = create_tween()
			enemy_hp_tween.tween_property(enemy_hp_bar, "value", float(enemy_hp), 0.45)
		else:
			enemy_hp_bar.value = float(enemy_hp)


func _update_stage_label() -> void:
	var stage_number: int = 1
	if GameState != null:
		var selected_value: Variant = GameState.get("selected_stage")
		if selected_value != null:
			stage_number = int(selected_value)

	if brod_battle:
		stage_label.text = "КЛЯКСЁНЫШ %d / %d   •   СЛОВО %d" % [brod_enemy, BROD_ENEMY_COUNT, total_words_played + 1]
	else:
		stage_label.text = "ЭТАП %d • СЛОВО %d" % [stage_number, total_words_played + 1]


func _handle_enemy_defeat() -> void:
	if not brod_battle or brod_enemy >= BROD_ENEMY_COUNT:
		await _finish_battle(true)
		return

	await _fade_brod_enemy(0.0, 0.40)
	brod_enemy += 1
	if enemy_sprite != null:
		enemy_sprite.position = enemy_start_position + Vector2(-64.0 if brod_enemy == 2 else 32.0, 19.0 * (brod_enemy - 1))
		_play_sprite_animation(enemy_sprite, "idle")
	await _fade_brod_enemy(1.0, 0.55)

	enemy_hp = ENEMY_MAX_HP
	_update_hp_bars(false)
	_show_next_question()


func _fade_brod_enemy(alpha: float, seconds: float) -> void:
	if enemy_sprite == null:
		return
	var fade := create_tween()
	fade.tween_property(enemy_sprite, "modulate:a", alpha, seconds)
	await fade.finished


func _finish_battle(victory: bool) -> void:
	if battle_finished:
		return
	battle_finished = true
	question_locked = true
	next_button.hide()
	_set_option_buttons_disabled(true)

	if victory:
		await _play_action_and_wait(enemy_sprite, "defeat")
		if brod_battle:
			await _fade_brod_enemy(0.0, 0.40)
		await _play_action_and_wait(hero_sprite, "victory")
			
		var stage_number: int = 1
		var stage_value: Variant = GameState.get("selected_stage")
		if stage_value != null:
			stage_number = int(stage_value)
		if GameState.has_method("complete_stage"):
			GameState.call("complete_stage", stage_number)
		elif GameState.has_method("complete_current_stage"):
			GameState.call("complete_current_stage")
		elif GameState.has_method("unlock_next_stage"):
			GameState.call("unlock_next_stage")

		outcome_title.text = "ПОБЕДА!"
		outcome_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.40))
		var result_text := "Три Кляксёныша побеждены." if brod_battle else "Кляксёнок побеждён."
		outcome_text.text = result_text + "\nПравильных ответов: %d из %d\nHP рыцаря: %d" % [correct_answers, total_words_played, hero_hp]
		if brod_battle and GameState.get_brod_checkpoint() == GameState.BrodCheckpoint.DEPARTURE:
			return_button.text = "ПРОДОЛЖИТЬ"
			retry_button.hide()
	else:
		await _play_action_and_wait(hero_sprite, "defeat")
		_play_sprite_animation(enemy_sprite, "idle")

		outcome_title.text = "ПОРАЖЕНИЕ"
		outcome_title.add_theme_color_override("font_color", Color(1.0, 0.58, 0.58))
		outcome_text.text = "Рыцарь потерял все HP.\nПравильных ответов: %d из %d\nHP Кляксёнка: %d" % [correct_answers, total_words_played, enemy_hp]

	quiz_panel.hide()
	outcome_panel.show()
	_update_hp_bars(false)
	battle_words_finished.emit(victory, hero_hp, enemy_hp)


func _show_loading_error(message: String) -> void:
	if word_label != null:
		if colored_word_label != null:
			colored_word_label.text = message
		else:
			word_label.text = message
		feedback_label.text = "Проверь res://data/words.json и вкладку Output в Godot."
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.65, 0.65))
	if next_button != null:
		next_button.hide()
	if options_container != null:
		for child: Node in options_container.get_children():
			child.queue_free()


func _on_next_pressed() -> void:
	if battle_finished:
		return
	_show_next_question()


func _on_retry_pressed() -> void:
	_start_battle()


func _on_return_to_map_pressed() -> void:
	if brod_battle and GameState.get_brod_checkpoint() == GameState.BrodCheckpoint.DEPARTURE:
		GameState.open_tikhiy_brod()
		return
	get_tree().change_scene_to_file(MAP_SCENE_PATH)
