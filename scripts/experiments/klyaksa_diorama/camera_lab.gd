extends Control

signal changed(settings: Dictionary)
signal accepted
signal cancelled
signal left_lab

const DioramaProfile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const LAKE_SAVE := "user://black_lake_camera.cfg"
const WALK_SAVE := "user://tikhiy_brod_camera.cfg"
const LAKE_PITCH := 24.0
const LAKE_RUN := 18.05
const LAKE_FOV := 42.0
const GRADE_DEFAULTS := {"fog": 100.0, "brightness": 100.0, "saturation": 100.0}
const INK := Color("#111827f5")
const GOLD := Color("#e3bd81")
const EDGE := Color("#9d7d5b")
const PALE := Color("#f0e5d7")

var is_walk := false
var extended_diorama := false
var living_diorama := false
var battle_save_path := LAKE_SAVE
var previous_defaults: Dictionary = {}
var battle_title := "Чёрное озеро"
var battle_overrides: Dictionary
var image_groups: Dictionary
var walk_camera_defaults: Dictionary
var values: Dictionary
var _colors: Dictionary[String, ColorPickerButton]
var _sliders: Dictionary[String, HSlider]
var _readouts: Dictionary[String, Label]
var _formats: Dictionary[String, String]
var _toggles: Dictionary[String, CheckButton]
var _options: Dictionary[String, OptionButton]
var _image_scroll: ScrollContainer
var _panel: PanelContainer
var _camera_fields: VBoxContainer
var _image_fields: VBoxContainer
var _camera_tab: Button
var _image_tab: Button
var _fitted_fov: Label
var _accept: Button
var _leave: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.custom_minimum_size.x = 302.0
	_panel.add_theme_stylebox_override("panel", _style(INK, EDGE, 10))
	add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	_panel.add_child(stack)
	stack.add_child(_label("Тихий Брод" if is_walk else battle_title, 23, GOLD))

	var tabs := HBoxContainer.new()
	stack.add_child(tabs)
	_camera_tab = _add_button(tabs, "Камера", _show_tab.bind(true))
	_image_tab = _add_button(tabs, "Изображение", _show_tab.bind(false))
	_camera_tab.toggle_mode = true
	_image_tab.toggle_mode = true
	_camera_fields = VBoxContainer.new()
	_camera_fields.add_theme_constant_override("separation", 3)
	stack.add_child(_camera_fields)
	_image_fields = VBoxContainer.new()
	_image_fields.add_theme_constant_override("separation", 3)
	if extended_diorama:
		_image_scroll = ScrollContainer.new()
		_image_scroll.custom_minimum_size.y = 323
		_image_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_image_scroll.scroll_deadzone = 12
		stack.add_child(_image_scroll)
		_image_fields.size_flags_horizontal = SIZE_EXPAND_FILL
		_image_scroll.add_child(_image_fields)
	else:
		stack.add_child(_image_fields)

	if extended_diorama:
		_add_button(_camera_fields, "Диорама", _reset)
	elif not is_walk:
		var presets := HBoxContainer.new()
		_camera_fields.add_child(presets)
		_add_button(presets, "Низко", _apply_lake_preset.bind(17.0, 103.0, 1.55))
		_add_button(presets, "Ходилка", _apply_lake_preset.bind(LAKE_PITCH, 100.0, 1.2))
		_add_button(presets, "Сверху", _apply_lake_preset.bind(38.0, 95.0, .70))
		_add_button(presets, "34°", _apply_lake_reference)
	_add_slider(_camera_fields, "pitch", "Наклон", "%.1f°",
		Vector3(18, 45, .5) if is_walk else Vector3(15, 42, .5))
	_add_slider(_camera_fields, "yaw", "Поворот", "%.1f°",
		Vector3(65, 105, .5) if is_walk else Vector3(-22, 22, .5))
	_add_slider(_camera_fields, "distance", "Дальность", "%.2f м",
		Vector3(23, 46, .25) if is_walk else Vector3(16, 32, .25))
	_add_slider(_camera_fields, "fov", "Угол обзора", "%.1f°",
		Vector3(16, 38, .5) if is_walk else Vector3(33, 58, .5))
	if not is_walk:
		_add_slider(_camera_fields, "height", "Высота кадра", "%.2f м", Vector3(.40, 2.15, .05))
	_fitted_fov = _label("", 13, PALE)
	_camera_fields.add_child(_fitted_fov)
	if extended_diorama:
		if living_diorama:
			_add_button(_image_fields, "Живая диорама", _apply_living_diorama)
		_add_image_option("quality", "Качество графики", ["Низкое", "Среднее", "Высокое", "Максимальное"])
		_add_image_option("shadows", "Качество теней", ["Контактные", "Мягкие", "Чёткие"])
		_add_image_toggle("dof", "Глубина резкости")
		_add_image_toggle("auto_focus", "Автофокус по арене")
		for item: Array in DioramaProfile.IMAGE_SLIDERS:
			_add_slider(_image_fields, item[0], item[1], item[2], item[3])
		for title: String in image_groups:
			_image_fields.add_child(_label(title, 18, GOLD))
			for item: Array in image_groups[title]:
				var key: String = item[0]
				var caption: String = item[1]
				match typeof(battle_overrides.get(key)):
					TYPE_BOOL:
						_add_image_toggle(key, caption)
					TYPE_COLOR:
						_add_color(key, caption)
					_:
						_add_slider(_image_fields, key, caption, item[2], item[3])
	else:
		_add_slider(_image_fields, "fog", "Плотность тумана", "%d%%", Vector3(0, 180, 5))
		_add_slider(_image_fields, "brightness", "Яркость", "%d%%", Vector3(55, 155, 5))
		_add_slider(_image_fields, "saturation", "Насыщенность", "%d%%", Vector3(0, 160, 5))

	var actions := HBoxContainer.new()
	stack.add_child(actions)
	_add_button(actions, "Сбросить", _reset)
	_accept = _add_button(actions, "Продолжить", accepted.emit)
	_leave = _add_button(stack, "В лабораторию", left_lab.emit)
	_apply(_load_settings())
	_show_tab(true)
	get_viewport().size_changed.connect(_reflow)
	_reflow()
	hide()


func open(action: String, can_leave: bool) -> void:
	_accept.text = action
	_leave.visible = can_leave
	show()


func persist() -> void:
	var file := ConfigFile.new()
	file.set_value("camera", "values", values)
	if file.save(_save_path()) != OK:
		push_warning("Не удалось сохранить настройки вида.")


func show_fitted_fov(actual: float) -> void:
	_fitted_fov.visible = actual > float(values["fov"]) + .25
	_fitted_fov.text = "Угол с учётом кадра: %.1f°" % actual


func _save_path() -> String:
	return WALK_SAVE if is_walk else battle_save_path


func _defaults() -> Dictionary:
	if extended_diorama:
		var profile := DioramaProfile.defaults()
		if living_diorama:
			profile["fov"] = DioramaProfile.LIVING_FOV
		profile.merge(battle_overrides, true)
		return profile
	var settings := GRADE_DEFAULTS.duplicate()
	if not is_walk:
		settings.merge(_lake_preset(LAKE_PITCH, 100.0, 1.2))
	else:
		settings.merge(walk_camera_defaults)
	return settings


func _lake_preset(pitch: float, zoom: float, height: float) -> Dictionary:
	var fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(LAKE_FOV * .5)) * 100.0 / zoom))
	return {"pitch": pitch, "yaw": 0.0, "distance": LAKE_RUN / cos(deg_to_rad(pitch)),
		"fov": fov, "height": height}


func _apply_lake_preset(pitch: float, zoom: float, height: float) -> void:
	_apply(values.merged(_lake_preset(pitch, zoom, height), true))


func _apply_lake_reference() -> void:
	_apply(values.merged(DioramaProfile.LAKE_CAMERA, true))


func _load_settings() -> Dictionary:
	var file := ConfigFile.new()
	if file.load(_save_path()) != OK and (is_walk or extended_diorama or file.load(LAKE_SAVE) != OK):
		return _defaults()
	var saved: Variant = file.get_value("camera", "values", {})
	if saved is Dictionary:
		for key: String in previous_defaults:
			if saved.get(key) == previous_defaults[key]:
				saved.erase(key)
		return saved
	if not is_walk and saved is Vector3 and saved.is_finite() and saved.y > 0:
		return _lake_preset(clampf(saved.x, 15.0, 42.0), saved.y, saved.z)
	return _defaults()


func _show_tab(camera: bool) -> void:
	_camera_fields.visible = camera
	_image_fields.visible = not camera
	if is_instance_valid(_image_scroll):
		_image_scroll.visible = not camera
	_camera_tab.set_pressed_no_signal(camera)
	_image_tab.set_pressed_no_signal(not camera)


func _reset() -> void:
	_apply(_defaults())


func _apply_living_diorama() -> void:
	_apply(values.merged(DioramaProfile.IMAGE, true).merged(DioramaProfile.LIVING_IMAGE, true))


func _reflow() -> void:
	if not is_inside_tree():
		return
	var canvas := get_viewport().get_visible_rect().size
	var unit := 1.0
	if is_walk:
		unit = canvas.x / (460.0 if canvas.x < canvas.y else 1200.0)
	_panel.scale = Vector2.ONE * unit
	_panel.position = Vector2(12.0 * unit, 16.0 * unit if is_walk else 60.0)


func _add_slider(stack: Control, key: String, title: String, format: String, limits: Vector3) -> void:
	var row := HBoxContainer.new()
	stack.add_child(row)
	var caption := _label(title, 16, PALE)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var readout := _label("", 16, GOLD)
	row.add_child(readout)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 26.0
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = limits.z
	slider.add_theme_stylebox_override("slider", _style(Color("#2c3346"), Color.TRANSPARENT, 2))
	slider.add_theme_stylebox_override("grabber_area", _style(Color("#735d52"), Color.TRANSPARENT, 2))
	slider.add_theme_stylebox_override("grabber_area_highlight", _style(Color("#9a7757"), Color.TRANSPARENT, 2))
	slider.value_changed.connect(_slider_changed.bind(key))
	stack.add_child(slider)
	_sliders[key] = slider
	_readouts[key] = readout
	_formats[key] = format


func _add_image_option(key: String, title: String, choices: Array[String]) -> void:
	_image_fields.add_child(_label(title, 16, PALE))
	var option := OptionButton.new()
	option.custom_minimum_size.y = 37
	for choice: String in choices:
		option.add_item(choice)
	option.item_selected.connect(_option_changed.bind(key))
	_image_fields.add_child(option)
	_options[key] = option


func _add_image_toggle(key: String, title: String) -> void:
	var toggle := CheckButton.new()
	toggle.text = title
	toggle.custom_minimum_size.y = 34
	toggle.toggled.connect(_toggle_changed.bind(key))
	_image_fields.add_child(toggle)
	_toggles[key] = toggle


func _add_color(key: String, title: String) -> void:
	var row := HBoxContainer.new()
	_image_fields.add_child(row)
	var caption := _label(title, 16, PALE)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(caption)
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(49, 30)
	picker.color_changed.connect(_color_changed.bind(key))
	row.add_child(picker)
	_colors[key] = picker


func _color_changed(color: Color, key: String) -> void:
	values[key] = color
	changed.emit(values)


func _option_changed(item: int, key: String) -> void:
	values[key] = item
	changed.emit(values)


func _toggle_changed(on: bool, key: String) -> void:
	values[key] = on
	changed.emit(values)


func _apply(settings: Dictionary) -> void:
	values = _defaults()
	for key: String in _sliders:
		var slider: HSlider = _sliders[key]
		var saved: Variant = settings.get(key)
		if (saved is float or saved is int) and is_finite(float(saved)):
			values[key] = clampf(float(saved), slider.min_value, slider.max_value)
		slider.set_value_no_signal(values[key])
		_readouts[key].text = _formats[key] % values[key]
	for key: String in _options:
		var option: OptionButton = _options[key]
		var saved: Variant = settings.get(key)
		if saved is int:
			values[key] = clampi(saved, 0, option.item_count - 1)
		option.select(values[key])
	for key: String in _toggles:
		if settings.get(key) is bool:
			values[key] = settings[key]
		_toggles[key].set_pressed_no_signal(values[key])
	for key: String in _colors:
		if settings.get(key) is Color:
			values[key] = settings[key]
		_colors[key].color = values[key]
	changed.emit(values)


func _slider_changed(value: float, key: String) -> void:
	values[key] = value
	_readouts[key].text = _formats[key] % value
	changed.emit(values)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		cancelled.emit()


func _label(title: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _add_button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 34
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", PALE)
	button.add_theme_stylebox_override("normal", _style(Color("#252e40"), EDGE, 5))
	button.add_theme_stylebox_override("hover", _style(Color("#42445a"), GOLD, 5))
	button.add_theme_stylebox_override("pressed", _style(Color("#514358"), GOLD, 5))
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
