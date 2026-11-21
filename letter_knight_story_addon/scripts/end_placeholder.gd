extends Control
## Временный экран окончания истории.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("121824")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size.x = 540.0
	column.add_theme_constant_override("separation", 20)
	center.add_child(column)

	var heading: Label = Label.new()
	heading.text = "ПОСЛЕДНЕЕ СЛОВО"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color("f1cf77"))
	heading.add_theme_font_size_override("font_size", 32)
	column.add_child(heading)

	var description: Label = Label.new()
	description.text = "У каждой истории есть начало.\nИ каждое слово имеет значение.\n\nЗдесь будет финальный рисунок комикса."
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.add_theme_font_size_override("font_size", 23)
	description.add_theme_color_override("font_color", Color("e6d7bd"))
	column.add_child(description)

	var start_again: Button = Button.new()
	start_again.text = "НАЧАТЬ СНАЧАЛА"
	start_again.custom_minimum_size.y = 48.0
	column.add_child(start_again)
	start_again.pressed.connect(StoryFlow.start_new_story)

	var demo_menu: Button = Button.new()
	demo_menu.text = "В МЕНЮ"
	demo_menu.custom_minimum_size.y = 48.0
	column.add_child(demo_menu)
	demo_menu.pressed.connect(StoryFlow.return_to_menu)
