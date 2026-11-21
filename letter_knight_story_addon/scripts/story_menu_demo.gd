extends Control

func _ready() -> void:
	_build_menu(true)


func _build_menu(show_arena_tests: bool) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("0d0d17")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = 420.0
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var heading: Label = Label.new()
	heading.text = "БУКВЕННЫЙ РЫЦАРЬ\nПОСЛЕДНЕЕ СЛОВО"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 29)
	heading.add_theme_color_override("font_color", Color("e8c884"))
	box.add_child(heading)

	_add_button(box, "НАЧАТЬ ИСТОРИЮ" if show_arena_tests else "НОВАЯ ИГРА", StoryFlow.start_new_story)
	_add_button(box, "ПРОДОЛЖИТЬ", Callable(StoryFlow, "resume_story"))

	if not show_arena_tests:
		_add_button(box, "КАРТА", StoryFlow.open_world_map)
		return

	var subheading: Label = Label.new()
	subheading.text = "ТЕСТ ПЯТИ АРЕН (для разработки)"
	subheading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subheading.add_theme_color_override("font_color", Color("a7a3b1"))
	box.add_child(subheading)

	var preview_names: Array[String] = [
		"1. ТИХИЙ БРОД — Кляксёныш",
		"2. БОЛОТО — Клякса",
		"3. БИБЛИОТЕКА — Чернилоплёт",
		"4. ПОДВАЛ — Путаник",
		"5. РУИНЫ — Словожор",
	]
	var stage_indexes: Array[int] = [1, 6, 9, 11, 14]
	for i in range(stage_indexes.size()):
		var target: int = stage_indexes[i]
		_add_button(box, preview_names[i], Callable(StoryFlow, "open_demo_step").bind(target))


func _add_button(box: VBoxContainer, label_text: String, action: Callable) -> void:
	var button: Button = Button.new()
	button.text = label_text
	button.custom_minimum_size.y = 44.0
	box.add_child(button)
	button.pressed.connect(action)
