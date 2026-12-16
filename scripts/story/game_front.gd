extends Control

const SAVE_PATH := "user://letter_knight_story.cfg"
const FOREST := preload("res://scenes/experiments/ForestTrail.tscn")
const IllustratedComic := preload("res://scripts/story/illustrated_comic.gd")
const DeveloperWords := preload("res://scripts/story/developer_words.gd")
const WordEditor := preload("res://scripts/story/developer_word_editor.gd")
const MENU_ART := preload("res://assets/story/campaign/knight-menu.webp")
const PROLOGUE_PAGES: Array[String] = [
	"res://assets/story/prologue/prologue-1.webp",
	"res://assets/story/prologue/prologue-2.webp",
]
const MIRA_PAGES: Array[String] = [
	"res://assets/story/forest-camp/camp-1.webp",
	"res://assets/story/forest-camp/camp-2.webp",
	"res://assets/story/forest-camp/camp-3.webp",
	"res://assets/story/forest-camp/camp-4.webp",
]
const FATHER_PAGES: Array[String] = [
	"res://assets/story/father-house/father-1.webp",
	"res://assets/story/father-house/father-2.webp",
]
const CHAPTERS := [
	"Пролог", "Тихий Брод", "Таверна", "Выход из Тихого Брода",
	"Бой с Кляксёнышем", "Лесная тропа", "Рассказ Миры", "Светлогорье",
	"Дом отца Миры", "Конец главы",
]

var lab
var checkpoint := -1
var story_active := false
var developer_preview := false
var _developer_words := DeveloperWords.new()
var _use_developer_words := false
var _screen: Control
var _list: VBoxContainer


func setup(host) -> void:
	lab = host
	_developer_words.load_saved()
	if not FileAccess.file_exists(DeveloperWords.SAVE_PATH):
		var dictionary := WordManager.new()
		if dictionary.load_database():
			var initials: Array[String] = []
			_developer_words.seed(dictionary.get_words_for_letters(initials))
	var save := ConfigFile.new()
	if save.load(SAVE_PATH) == OK:
		checkpoint = clampi(int(save.get_value("story", "checkpoint", -1)), -1, CHAPTERS.size() - 1)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_home()


func show_home() -> void:
	story_active = false
	developer_preview = false
	_use_developer_words = false
	_panel("Буквенный рыцарь", "", true)
	var resume := _button("Продолжить" if checkpoint < 0 else "Продолжить · " + CHAPTERS[checkpoint], _continue)
	resume.disabled = checkpoint < 0
	_button("Сюжет", _new_story)
	_button("Бои на выбор", _show_battles)
	_button("Словарь", _show_dictionary)
	_button("Режим разработчика", _show_developer)


func show_return_menu() -> void:
	if developer_preview:
		_show_developer()
	else:
		show_home()


func _show_developer() -> void:
	story_active = false
	developer_preview = true
	_panel("Режим разработчика", "Сюжетные этапы можно проходить в любом порядке. Сюжетное сохранение не изменится.")
	_button("Редактор слов", _show_word_editor)
	_button("Все бои", _show_battles)
	for step in range(CHAPTERS.size() - 1):
		_button(CHAPTERS[step], _go.bind(step))
	_button("В главное меню", show_home)


func _new_story() -> void:
	if checkpoint > 0 and checkpoint < CHAPTERS.size() - 1:
		_panel("Начать сюжет заново?", "Текущая контрольная точка будет заменена.")
		_button("Начать сначала", _go.bind(0))
		_button("Назад", show_home)
	else:
		_go(0)


func developer_word_pool() -> Array:
	return _developer_words.ready_questions() if developer_preview and _use_developer_words else []


func _show_word_editor() -> void:
	var editor := WordEditor.new()
	editor.bank = _developer_words
	editor.back_requested.connect(_show_developer, CONNECT_DEFERRED)
	editor.battle_requested.connect(_test_developer_words, CONNECT_DEFERRED)
	_replace_screen(editor)


func _test_developer_words() -> void:
	_use_developer_words = true
	_show_battles()


func _continue() -> void:
	_go(checkpoint)


func _go(step: int) -> void:
	if not developer_preview and not _save(step):
		_panel("Сюжет", "Не удалось записать контрольную точку. Повтори попытку.")
		_button("Повторить", _go.bind(step))
		_button("В главное меню", show_home)
		return
	story_active = true
	match step:
		0: _illustrated_comic(PROLOGUE_PAGES, "Войти в Тихий Брод", 1)
		1: _play(lab.start_route_walk)
		2: _play(lab._start_tavern_comic)
		3: _play(lab.start_route_walk.bind(false, true))
		4: _play(lab._start_exit_duel)
		5: _walk("forest", 6)
		6: _illustrated_comic(MIRA_PAGES, "В Светлогорье", 7)
		7: _walk("town", 8)
		8: _illustrated_comic(FATHER_PAGES, "Завершить главу", 9)
		9:
			lab.open_menu(false)
			story_active = false
			_panel("Глава пройдена", "Рыцарь довёл Миру до дома. История пропавших букв продолжается.")
			_button("Назад", show_return_menu)


func advance_to(step: int) -> void:
	_go(step)


func record_forest() -> void:
	if not developer_preview:
		_save(5)


func _save(step: int) -> bool:
	var save := ConfigFile.new()
	save.set_value("story", "checkpoint", step)
	var temp := SAVE_PATH + ".tmp"
	if save.save(temp) != OK or DirAccess.rename_absolute(temp, SAVE_PATH) != OK:
		return false
	checkpoint = step
	return true


func _walk(location: String, next_step: int) -> void:
	hide()
	lab.open_menu(false)
	lab.view.hide()
	var scene = FOREST.instantiate()
	scene.story_location = location
	scene.lab_requested.connect(lab.open_menu, CONNECT_DEFERRED)
	scene.story_finished.connect(_go.bind(next_step), CONNECT_DEFERRED)
	lab.forest = scene
	lab.add_child(scene)
	lab._fit_window()


func _play(action: Callable) -> void:
	hide()
	action.call()


func _show_battles() -> void:
	story_active = false
	_panel("Бои на выбор", "Выбери противника")
	if developer_preview:
		var use_editor := CheckButton.new()
		use_editor.text = "Слова из редактора"
		use_editor.disabled = _developer_words.ready_questions().is_empty()
		use_editor.button_pressed = _use_developer_words and not use_editor.disabled
		use_editor.toggled.connect(func(enabled): _use_developer_words = enabled)
		_list.add_child(use_editor)
	_button("Кляксёныш · выход из Тихого Брода", _play.bind(lab._start_exit_duel))
	_button("Клякса · Чёрное озеро", _play.bind(lab.start_miniature_lake))
	_button("Чернилоплёт · библиотека", _play.bind(lab.start_library_diorama))
	_button("Путаник · подземная лаборатория", _play.bind(lab.start_putanik_diorama))
	_button("Словожор · руины", _play.bind(lab.start_slovozhor))
	_button("Назад", show_return_menu)


func _show_dictionary() -> void:
	_panel("Словарь", "Здесь можно проверить написание и найти слово.")
	var source := WordManager.new()
	source.load_database()
	var dictionary: Dictionary = source.database
	var words := PackedStringArray()
	for entries: Array in dictionary.values():
		for entry: Dictionary in entries:
			words.append(entry["fullWord"])
	words.sort()
	var search := LineEdit.new()
	search.placeholder_text = "Найти слово"
	search.custom_minimum_size.y = 42
	_list.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 280
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_list.add_child(scroll)
	var results := ItemList.new()
	results.auto_height = true
	results.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(results)
	search.text_changed.connect(_filter.bind(words, results))
	_filter("", words, results)
	_button("Назад", show_home)


func _filter(query: String, words: PackedStringArray, results: ItemList) -> void:
	results.clear()
	var needle := query.strip_edges().to_lower()
	for word in words:
		if needle.is_empty() or needle in word.to_lower():
			results.add_item(word)
	if not results.item_count:
		results.add_item("По этому запросу ничего не найдено")


func _illustrated_comic(pages: Array[String], action: String, next_step: int) -> void:
	var comic := IllustratedComic.new()
	comic.pages = pages
	comic.final_action = action
	_play(lab._open_comic.bind(comic, _go.bind(next_step)))


func _replace_screen(screen: Control) -> void:
	lab.view.hide()
	show()
	if is_instance_valid(_screen):
		remove_child(_screen)
		_screen.queue_free()
	_screen = screen
	add_child(screen)


func _panel(title: String, text: String, home := false) -> void:
	var background := ColorRect.new()
	background.color = Color("#101622")
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_replace_screen(background)
	if home:
		_add_home_art(background)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for edge: String in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + edge, 24)
	if home:
		margins.add_theme_constant_override("margin_left", 42)
	background.add_child(margins)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margins.add_child(scroll)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	center.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(center)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_SHRINK_BEGIN if home else SIZE_SHRINK_CENTER
	var available := get_window().content_scale_size.x - (77.0 if home else 56.0)
	_list.custom_minimum_size.x = minf(available, 384.0 if home else 620.0)
	_list.add_theme_constant_override("separation", 13)
	center.add_child(_list)
	var heading := Label.new()
	heading.text = title
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_color_override("font_color", Color("#efcb8d"))
	heading.add_theme_font_size_override("font_size", 48 if home else 32)
	if home:
		heading.add_theme_color_override("font_shadow_color", Color("#111522"))
		heading.add_theme_constant_override("shadow_offset_y", 2)
	_list.add_child(heading)
	if text.is_empty():
		return
	var description := Label.new()
	description.text = text
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 21)
	_list.add_child(description)


func _add_home_art(parent: Control) -> void:
	var art := TextureRect.new()
	art.texture = MENU_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	art.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(art)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .35, 1.0])
	gradient.colors = PackedColorArray([Color("#080b16cc"), Color("#080b1679"), Color("#080b1600")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.height = 1
	var scrim := TextureRect.new()
	scrim.texture = texture
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scrim.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(scrim)


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 46.0
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color("#f4e3bf"))
	button.add_theme_color_override("font_hover_color", Color("#fff4d8"))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#171d2cf2")
		style.border_color = Color("#7d694d")
		if state == "hover" or state == "pressed":
			style.bg_color = Color("#2a3146")
			style.border_color = Color("#dfb675")
		elif state == "disabled":
			style.bg_color = Color("#111726b5")
			style.border_color = Color("#3d465c")
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		style.content_margin_left = 14
		style.content_margin_right = 14
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action, CONNECT_DEFERRED)
	_list.add_child(button)
	return button
