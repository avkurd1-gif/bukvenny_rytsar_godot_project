extends Control

signal continued
signal lab_requested
signal fullscreen_requested


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Color("#101321")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	center.add_child(stack)
	var title := Label.new()
	title.text = "Комикс"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#efca8d"))
	title.add_theme_font_size_override("font_size", 25)
	stack.add_child(title)

	var page := Panel.new()
	page.custom_minimum_size = Vector2(310, 160)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#07080e")
	paper.border_color = Color("#776447")
	paper.set_border_width_all(1)
	page.add_theme_stylebox_override("panel", paper)
	stack.add_child(page)
	_button(stack, "Продолжить", continued.emit)
	_button(stack, "Полный экран", fullscreen_requested.emit)
	_button(stack, "В лабораторию", lab_requested.emit)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		lab_requested.emit()
	elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		continued.emit()


func _button(parent: Control, label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 48
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	parent.add_child(button)
