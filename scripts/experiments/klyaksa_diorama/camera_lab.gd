extends Control

signal changed(pitch: float, zoom: float, height: float)
signal accepted
signal left_lab

const SAVE_PATH := "user://black_lake_camera.cfg"
const DEFAULTS := Vector3(24.0, 100.0, 1.20)
const LOW := Vector3(17.0, 103.0, 1.55)
const HIGH := Vector3(38.0, 95.0, .70)
const MINIMUM := Vector3(15.0, 79.0, .40)
const MAXIMUM := Vector3(42.0, 107.0, 2.15)
const INK := Color("#111827f5")
const GOLD := Color("#e3bd81")
const EDGE := Color("#9d7d5b")
const PALE := Color("#f0e5d7")

var values := DEFAULTS
var _sliders: Array[HSlider] = []
var _readout: Array[Label] = []
var _accept: Button
var _leave: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 130)
	panel.custom_minimum_size.x = 270
	panel.add_theme_stylebox_override("panel", _style(INK, EDGE, 12))
	add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	panel.add_child(stack)
	stack.add_child(_label("Камера", 25, GOLD))

	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 5)
	stack.add_child(presets)
	_add_button(presets, "Низко", _apply.bind(LOW), 15)
	_add_button(presets, "Ходилка", _apply.bind(DEFAULTS), 15)
	_add_button(presets, "Сверху", _apply.bind(HIGH), 15)

	_add_slider(stack, "Наклон", 0, .5)
	_add_slider(stack, "Масштаб", 1, 1.0)
	_add_slider(stack, "Высота кадра", 2, .05)
	_add_button(stack, "Сбросить", _apply.bind(DEFAULTS), 16)
	_accept = _add_button(stack, "Начать бой", accepted.emit, 18)
	_leave = _add_button(stack, "В лабораторию", left_lab.emit, 16)
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		var saved: Variant = file.get_value("camera", "values", DEFAULTS)
		if saved is Vector3 and saved.is_finite():
			values = saved.clamp(MINIMUM, MAXIMUM)
	_apply(values)
	hide()


func open(preflight: bool) -> void:
	_accept.text = "Начать бой" if preflight else "Продолжить бой"
	_leave.visible = preflight
	show()


func persist() -> void:
	var file := ConfigFile.new()
	file.set_value("camera", "values", values)
	if file.save(SAVE_PATH) != OK:
		push_warning("Не удалось сохранить настройки камеры Чёрного озера.")


func _add_slider(stack: VBoxContainer, title: String, index: int, step: float) -> void:
	var row := HBoxContainer.new()
	stack.add_child(row)
	var name := _label(title, 16, PALE)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var readout := _label("", 16, GOLD)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(readout)
	_readout.append(readout)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 32
	slider.min_value = MINIMUM[index]
	slider.max_value = MAXIMUM[index]
	slider.step = step
	slider.add_theme_stylebox_override("slider", _style(Color("#2c3346"), Color.TRANSPARENT, 2))
	slider.add_theme_stylebox_override("grabber_area", _style(Color("#735d52"), Color.TRANSPARENT, 2))
	slider.add_theme_stylebox_override("grabber_area_highlight", _style(Color("#9a7757"), Color.TRANSPARENT, 2))
	slider.value_changed.connect(_slider_changed.bind(index))
	stack.add_child(slider)
	_sliders.append(slider)


func _apply(selection: Vector3) -> void:
	values = selection
	for i: int in _sliders.size():
		_sliders[i].set_value_no_signal(values[i])
	_show_values()


func _slider_changed(value: float, index: int) -> void:
	values[index] = value
	_show_values()


func _show_values() -> void:
	_readout[0].text = "%.1f°" % values.x
	_readout[1].text = "%d%%" % roundi(values.y)
	_readout[2].text = "%.2f м" % values.z
	changed.emit(values.x, values.y, values.z)


func _label(title: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _add_button(parent: Control, title: String, action: Callable, size: int) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 35
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_color_override("font_color", PALE)
	button.add_theme_stylebox_override("normal", _style(Color("#252e40"), EDGE, 5))
	button.add_theme_stylebox_override("hover", _style(Color("#42445a"), GOLD, 5))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _style(fill: Color, edge: Color, padding: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style
