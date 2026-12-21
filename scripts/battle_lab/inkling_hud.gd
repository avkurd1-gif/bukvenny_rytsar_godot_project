extends Control

signal answered(letter: String)
signal restarted
signal lab_requested

const TouchStick := preload("res://scripts/ui/touch_stick.gd")
const EDGE := Color("#526071")
const PALE := Color("#ece6d8")
const MUTED := Color("#b7c3cc")
const GOLD := Color("#f0c77e")
const WordLine := preload("res://scripts/battle_lab/lab_word_line.gd")
const WordTiles := preload("res://scripts/battle_lab/lab_word_tiles.gd")

var _hp: Label
var _phase: Label
var _progress: Label
var _meter: ProgressBar
var _word_panel: PanelContainer
var _word_tiles: WordTiles
var _word_title: WordLine
var _caption: Label
var _correction: Label
var _letters: HBoxContainer
var _restart: Button
var _wave: VBoxContainer
var _time: Label
var _dpad: Control
var _stick: TouchStick
var _buttons: Dictionary = {}
var _touches: Dictionary = {}


func build() -> void:
	var ink := ColorRect.new()
	ink.color = Color("#0c1421e9")
	ink.position = Vector2.ZERO
	ink.size = Vector2(1024, 66)
	ink.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ink)
	var rule := ColorRect.new()
	rule.color = Color("#78859888")
	rule.position = Vector2(0, 65)
	rule.size = Vector2(1024, 1)
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(rule)

	_hp = _label("Рыцарь", 22, PALE)
	_place(_hp, Rect2(26, 10, 248, 28))
	_meter = ProgressBar.new()
	_meter.max_value = 100
	_meter.show_percentage = false
	_meter.add_theme_stylebox_override("background", _plate(Color("#30394b"), Color.TRANSPARENT))
	_meter.add_theme_stylebox_override("fill", _plate(Color("#d59175"), Color.TRANSPARENT))
	_place(_meter, Rect2(27, 45, 205, 7))

	_phase = _label("", 23, PALE, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_phase, Rect2(266, 11, 402, 41))
	_progress = _label("", 18, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_progress, Rect2(680, 11, 168, 40))
	var lab_button := _button("В лабораторию", 16)
	_place(lab_button, Rect2(862, 10, 146, 46))
	lab_button.pressed.connect(lab_requested.emit)

	_build_word_panel()
	_build_word_row()
	_build_direction_pad()

	_wave = VBoxContainer.new()
	_wave.alignment = BoxContainer.ALIGNMENT_CENTER
	_wave.mouse_filter = MOUSE_FILTER_IGNORE
	_place(_wave, Rect2(389, 494, 245, 67))
	_time = _label("", 23, PALE, HORIZONTAL_ALIGNMENT_CENTER)
	_wave.add_child(_time)
	var cue := _label("УКЛОНЯЙСЯ", 15, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_wave.add_child(cue)


func _build_word_panel() -> void:
	_word_panel = PanelContainer.new()
	_word_panel.add_theme_stylebox_override("panel", _plate(Color("#101827ed"), EDGE, 13))
	_place(_word_panel, Rect2(150, 473, 724, 86))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 13)
	_word_panel.add_child(row)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 3)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(column)
	_word_title = WordLine.new()
	_word_title.add_theme_font_size_override("normal_font_size", 31)
	column.add_child(_word_title)
	_caption = _label("", 18, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(_caption)
	_restart = _button("Сыграть ещё раз", 21)
	_restart.custom_minimum_size = Vector2(225, 59)
	_restart.size_flags_vertical = SIZE_SHRINK_CENTER
	_restart.pressed.connect(restarted.emit)
	row.add_child(_restart)


func _build_word_row() -> void:
	_word_tiles = WordTiles.new()
	_place(_word_tiles, WordTiles.ROW)
	_letters = HBoxContainer.new()
	_letters.alignment = BoxContainer.ALIGNMENT_CENTER
	_letters.add_theme_constant_override("separation", 8)
	_place(_letters, WordTiles.ANSWERS)
	_correction = _label("", 19, Color("#f0a08d"), HORIZONTAL_ALIGNMENT_CENTER)
	_correction.add_theme_stylebox_override("normal", _plate(Color("#101827ed"), EDGE, 8))
	_place(_correction, WordTiles.ANSWERS.grow_individual(0, -5, 0, -5))


func _build_direction_pad() -> void:
	if TouchStick.supported():
		_stick = TouchStick.new()
		_dpad = _stick
		add_child(_stick)
		_stick.fit(Vector2(1024, 576), 1.0)
		return
	_dpad = Control.new()
	_dpad.mouse_filter = MOUSE_FILTER_IGNORE
	_place(_dpad, Rect2(20, 404, 216, 160))
	var directions := {
		"up": [Vector2(70, 0), Vector2i.UP, "Вверх"],
		"left": [Vector2(0, 70), Vector2i.LEFT, "Влево"],
		"down": [Vector2(70, 70), Vector2i.DOWN, "Вниз"],
		"right": [Vector2(140, 70), Vector2i.RIGHT, "Вправо"],
	}
	for key: String in directions:
		var data: Array = directions[key]
		var button := _button("", 19)
		button.icon = _arrow(data[1])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.tooltip_text = data[2]
		button.focus_mode = FOCUS_NONE
		button.button_mask = MOUSE_BUTTON_MASK_LEFT
		button.position = data[0]
		button.size = Vector2(63, 63)
		_dpad.add_child(button)
		_buttons[key] = button


func show_for_intro() -> void:
	show_settle()
	_word_panel.hide()
	_word_tiles.clear_word()


func show_word(task: Dictionary) -> void:
	show_settle()
	_word_panel.hide()
	update_word(task, [])
	_show_choices(task["options"])


func update_word(task: Dictionary, entered: Array[String]) -> void:
	_word_tiles.show_question(task["word"], entered)


func _show_choices(options: Array) -> void:
	for child: Node in _letters.get_children():
		_letters.remove_child(child)
		child.queue_free()
	var spacing := _letters.get_theme_constant("separation") * (options.size() - 1)
	var button_width := minf(70.0, floorf((WordTiles.ANSWERS.size.x - spacing) / options.size()))
	for letter: String in options:
		var button := _button(letter, 26)
		button.custom_minimum_size = Vector2(button_width, 58)
		button.pressed.connect(answered.emit.bind(letter))
		_letters.add_child(button)
	_letters.show()


func show_answer(task: Dictionary, success: bool) -> void:
	show_settle()
	_word_tiles.restore_word(task)
	if not success:
		_correction.text = "Правильно — %s" % task["fullWord"]
		_correction.show()


func show_defense() -> void:
	_word_panel.hide()
	_correction.hide()
	_dpad.show()
	_wave.show()
	_time.text = ""


func show_settle() -> void:
	_dpad.hide()
	_touches.clear()
	_wave.hide()
	_letters.hide()
	_correction.hide()


func show_result(title: String, count: int, total: int, wrong: int, hits: int) -> void:
	var detail := "%d из %d слов  •  ошибок %d  •  попаданий %d" % [count, total, wrong, hits]
	_word_tiles.clear_word()
	_show_panel(title, detail, GOLD if count == total else Color("#ffb3ad"))
	_restart.show()


func refresh(health: int, count: int, total: int, stage: int, progress: int, name: String) -> void:
	_hp.text = "Рыцарь  %d / %d" % [health, roundi(_meter.max_value)]
	_meter.value = health
	_phase.text = "%s  ·  %s" % [["I", "II", "III"][stage], name]
	_progress.text = "Слова %d / %d   ·   %d / 4" % [count, total, progress]


func set_wave_time(seconds: float) -> void:
	_time.text = "%.1f с" % maxf(seconds, 0.0)


func set_wave_hint(text: String) -> void:
	var hint := _wave.get_child(1) as Label
	hint.text = text


func direction() -> Vector2:
	var right := _held("right") or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
	var left := _held("left") or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
	var down := _held("down") or Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S)
	var up := _held("up") or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)
	var keys := Vector2(float(right) - float(left), float(down) - float(up))
	if _stick and _stick.is_visible_in_tree():
		keys += _stick.direction
	return keys.limit_length()


func _held(key: String) -> bool:
	return _touches.values().has(key) or (_buttons.has(key) and _buttons[key].button_pressed)


func _input(event: InputEvent) -> void:
	if _dpad == null or not _dpad.is_visible_in_tree():
		return
	if _stick:
		if _stick.consume(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var tracked := _touches.erase(event.index)
		if event.pressed:
			tracked = _track(event.index, event.position) or tracked
		if tracked:
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_track(event.index, event.position)
		get_viewport().set_input_as_handled()


func _track(id: int, point: Vector2) -> bool:
	for key: String in _buttons:
		if _buttons[key].get_global_rect().has_point(point):
			_touches[id] = key
			return true
	if _touches.has(id):
		_touches[id] = ""
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touches.clear()


func _show_panel(title: String, detail: String, tint: Color) -> void:
	show_settle()
	_word_panel.size.y = 86
	_word_panel.show()
	_word_title.display(title, tint)
	_caption.text = detail
	_caption.add_theme_color_override("font_color", MUTED)
	_caption.visible = not detail.is_empty()
	_restart.hide()


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	add_child(control)


func _label(text: String, font_size: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func _button(text: String, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", PALE)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_stylebox_override("normal", _plate(Color("#242f43ed"), EDGE, 9))
	button.add_theme_stylebox_override("hover", _plate(Color("#384658"), GOLD, 9))
	button.add_theme_stylebox_override("pressed", _plate(Color("#303d4e"), GOLD, 9))
	return button


func _plate(tint: Color, border: Color, inset := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0 else 0)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(inset)
	return style


func _arrow(direction: Vector2i) -> ImageTexture:
	var icon := Image.create_empty(31, 31, false, Image.FORMAT_RGBA8)
	var perpendicular := Vector2i(-direction.y, direction.x)
	for x: int in range(-10, 10):
		var half := 3 if x < 0 else 10 - x
		for y: int in range(-half, half + 1):
			icon.set_pixelv(Vector2i(15, 15) + direction * x + perpendicular * y, PALE)
	return ImageTexture.create_from_image(icon)
