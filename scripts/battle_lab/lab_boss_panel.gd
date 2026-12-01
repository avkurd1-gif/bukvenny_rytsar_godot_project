extends VBoxContainer

signal phase_changed

var phase_pick: OptionButton
var _settings: GridContainer
var _hp: SpinBox
var _speed: SpinBox
var _warning: SpinBox
var _flood: SpinBox
var _shake: CheckButton


func build(data: Dictionary) -> void:
	var caption := Label.new()
	caption.text = "Этап сражения"
	add_child(caption)
	phase_pick = OptionButton.new()
	phase_pick.custom_minimum_size.y = 43
	phase_pick.add_item("Полный бой")
	for phase: Dictionary in data["phases"]:
		phase_pick.add_item(phase["name"])
	phase_pick.item_selected.connect(func(_index: int) -> void: phase_changed.emit())
	add_child(phase_pick)
	var advanced := CheckButton.new()
	advanced.text = "Настройки Кляксы"
	advanced.custom_minimum_size.y = 40
	add_child(advanced)
	_settings = GridContainer.new()
	_settings.columns = 2
	add_child(_settings)
	_hp = _number("Здоровье Кляксы", 90, 360, 5, float(data["hp"]), " HP")
	_speed = _number("Скорость снарядов", 0.50, 1.50, .05, 1.00, "×")
	_warning = _number("Предупреждение", .35, 1.80, .05, float(data["warning"]), " с")
	_flood = _number("Ширина участка", 0., 12.5, .5, float(data["flood_width"]) * 100.0, "%")
	_shake = CheckButton.new()
	_shake.text = "Тряска в переходах"
	_shake.button_pressed = true
	_settings.add_child(_shake)
	_settings.hide()
	advanced.toggled.connect(_settings.set_visible)


func options() -> Dictionary:
	return {
		"stage": phase_pick.selected - 1, "hp": int(_hp.value), "speed": _speed.value,
		"warning": _warning.value, "flood": _flood.value / 100.0, "shake": _shake.button_pressed,
	}


func _number(caption: String, low: float, high: float, step: float, value: float, unit: String) -> SpinBox:
	var label := Label.new()
	label.text = caption
	_settings.add_child(label)
	var number := SpinBox.new()
	number.min_value = low
	number.max_value = high
	number.step = step
	number.value = value
	number.suffix = unit
	number.custom_minimum_size = Vector2(125, 34)
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings.add_child(number)
	return number
