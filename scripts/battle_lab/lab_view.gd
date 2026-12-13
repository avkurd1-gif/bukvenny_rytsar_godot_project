extends Control

signal start_requested(enemy: int, difficulty: int, pattern: String, sequence: bool, immortal: bool, hitboxes: bool, debug: bool, mode: int)
signal inkling_requested
signal webweaver_requested
signal putanik_requested
signal slovozhor_requested(stage: int)
signal answered(letter: String)
signal power_changed(enabled: bool)
signal action_requested
signal restart_requested
signal next_requested
signal boss_requested(stage: int)
signal diorama_requested(stage: int)
signal diorama_camera_requested(stage: int)
signal miniature_lake_requested(stage: int)
signal knight_lighting_requested
signal boss_lighting_requested
signal comic_requested
signal walk_requested
signal walk_camera_requested
signal exit_duel_requested
signal library_diorama_requested
signal putanik_diorama_requested
signal exit_camera_requested
signal forest_requested
signal menu_requested
signal quit_requested

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const Arena := preload("res://scripts/battle_lab/lab_arena.gd")
const Banner := preload("res://scripts/battle_lab/lab_banner.gd")
const WordLine := preload("res://scripts/battle_lab/lab_word_line.gd")
const GOLD := Color("#ffd487")
const PALE := Color("#d1d9ed")
const RED := Color("#f3a5b1")
const INKLING_INDEX := 0
const WEBWEAVER_INDEX := 2
const PUTANIK_INDEX := 3
const SLOVOZHOR_INDEX := 4
const BATTLE_TEMPOS := [.65, .80, 1.0, 1.15, 1.30]

var arena: Arena
var banner: Banner
var menu: VBoxContainer
var battle: VBoxContainer
var knight_style_pick: OptionButton
var enemy_pick: OptionButton
var tempo_pick: OptionButton
var mode_pick: OptionButton
var boss_phase_pick: OptionButton
var slovozhor_phase_pick: OptionButton
var pattern_pick: OptionButton
var difficulty_pick: OptionButton
var immortal_toggle: CheckButton
var hitbox_toggle: CheckButton
var debug_toggle: CheckButton
var status: Label
var opponent: Label
var hp: Label
var light: Label
var debug_text: Label
var prompt: WordLine
var letters: HFlowContainer
var feedback: Label
var word_box: VBoxContainer
var controls: HFlowContainer
var power: CheckButton
var hunt_power: CheckButton
var advance: Button
var next: Button
var _config: Dictionary
var _menu_guide: Label
var _forest_button: Button
var _inputs: Dictionary = {}
var _fingers: Dictionary = {}
var _center: CenterContainer
var _veil: ColorRect
var _mode_label: Label
var _pattern_label: Label
var _difficulty_label: Label
var _slovozhor_phase_label: Label
var _cheats: HFlowContainer
var _show_archive := false
var _middle: Control
var _arena_height := 192.0


func build(config: Dictionary, show_archive: bool) -> void:
	_config = config
	_show_archive = show_archive
	theme = _theme()
	var background := ColorRect.new()
	background.color = Color("#101321")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	_center = CenterContainer.new()
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_center)
	menu = _panel()
	battle = _panel()
	_build_menu()
	_build_battle()
	_veil = ColorRect.new()
	_veil.color = Color("#110c1e")
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_veil)
	resized.connect(_reflow)
	_reflow()
	show_menu()


func _panel() -> VBoxContainer:
	var panel := PanelContainer.new()
	_center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	panel.add_child(stack)
	return stack


func _build_menu() -> void:
	var title := _label(menu, "Battle Lab", 27)
	title.add_theme_color_override("font_color", GOLD)
	_label(menu, "Буквенный рыцарь · испытание боевой системы", 16)
	var appearance := HBoxContainer.new()
	menu.add_child(appearance)
	knight_style_pick = _picker(appearance, "Облик рыцаря", ["Прежний", "Упрощённый"])
	var appearance_label := appearance.get_child(0) as Label
	appearance_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	knight_style_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	knight_style_pick.select(1 if KnightStyle.is_simplified() else 0)
	knight_style_pick.item_selected.connect(
		func(index: int) -> void: KnightStyle.set_simplified(index == 1))
	_label(menu, "Маршрут", 16)
	var stages := HFlowContainer.new()
	menu.add_child(stages)
	_button(stages, "Пустой комикс", comic_requested.emit)
	_button(stages, "Ходилка", walk_requested.emit)
	_button(stages, "Бой у выхода", exit_duel_requested.emit)
	_button(stages, "Библиотека — диорама", library_diorama_requested.emit)
	_button(stages, "Подземная лаборатория", putanik_diorama_requested.emit)
	var cameras := HFlowContainer.new()
	menu.add_child(cameras)
	_button(cameras, "Камера ходилки", walk_camera_requested.emit)
	_button(cameras, "Камера Кляксёныша", exit_camera_requested.emit)
	var lake := HFlowContainer.new()
	menu.add_child(lake)
	_button(lake, "Бой с Кляксой",
		func() -> void: diorama_requested.emit(boss_phase_pick.selected - 1))
	_button(lake, "Камера Кляксы",
		func() -> void: diorama_camera_requested.emit(boss_phase_pick.selected - 1))
	_button(lake, "Клякса — диорама",
		func() -> void: miniature_lake_requested.emit(boss_phase_pick.selected - 1))
	_button(lake, "Свет на рыцаре", knight_lighting_requested.emit)
	_button(lake, "Свет на Кляксе", boss_lighting_requested.emit)
	boss_phase_pick = _phase_picker(_config["boss"]["phases"], "Фаза Кляксы")
	var tempo_labels: Array[String] = []
	for speed: float in BATTLE_TEMPOS:
		tempo_labels.append("%d%%" % roundi(speed * 100.0))
	tempo_pick = _picker(menu, "Скорость боя", tempo_labels)
	tempo_pick.select(BATTLE_TEMPOS.find(1.0))
	immortal_toggle = _check(menu, "Режим бога")
	var encounters := ["Кляксёныш — 2D-бой", _config["boss"]["name"], "Чернилоплёт — библиотека",
		"Путаник — подземная мастерская", _config["slovozhor"]["name"]]
	if _show_archive:
		encounters = ["Кляксёныш №1", "Кляксёныш №2", "Кляксёныш №3", "Все трое по порядку", _config["boss"]["name"]]
	enemy_pick = _picker(menu, "Противник", encounters)
	mode_pick = _picker(menu, "Режим", ["A · Классический бой", "B · Охота за буквами", "C · Тактическое слово (позже)"])
	_mode_label = menu.get_child(mode_pick.get_index() - 1)
	mode_pick.set_item_disabled(2, true)
	slovozhor_phase_pick = _phase_picker(_config["slovozhor"]["phases"])
	_slovozhor_phase_label = menu.get_child(slovozhor_phase_pick.get_index() - 1)
	pattern_pick = _picker(menu, "Паттерн", [])
	_pattern_label = menu.get_child(pattern_pick.get_index() - 1)
	var difficulty_names: Array[String] = []
	for difficulty: Dictionary in _config["difficulties"]:
		difficulty_names.append(difficulty["name"])
	difficulty_pick = _picker(menu, "Сложность", difficulty_names)
	_difficulty_label = menu.get_child(difficulty_pick.get_index() - 1)
	difficulty_pick.select(1)
	_cheats = HFlowContainer.new()
	menu.add_child(_cheats)
	hitbox_toggle = _check(_cheats, "Хитбоксы")
	debug_toggle = _check(_cheats, "Отладка")
	_menu_guide = _label(menu, "", 14)
	var actions := HFlowContainer.new()
	menu.add_child(actions)
	_button(actions, "Начать бой", _start, true)
	_forest_button = _button(actions, "Тёмный лес", forest_requested.emit)
	_button(actions, "Полный экран", _toggle_fullscreen)
	_button(actions, "Закрыть лабораторию", quit_requested.emit)
	enemy_pick.item_selected.connect(_patterns_for)
	_patterns_for(0)


func _phase_picker(phases: Array, title := "Этап сражения") -> OptionButton:
	var choices: Array[String] = ["Полный бой"]
	for phase: Dictionary in phases:
		choices.append(phase["name"])
	return _picker(menu, title, choices)


func battle_tempo() -> float:
	return BATTLE_TEMPOS[tempo_pick.selected]


func _patterns_for(index: int) -> void:
	pattern_pick.clear()
	pattern_pick.add_item("По очереди")
	pattern_pick.set_item_metadata(0, "")
	var boss := index == _boss_index()
	_forest_button.visible = boss
	var slovozhor := not _show_archive and index == SLOVOZHOR_INDEX
	var sequential: bool = _show_archive and index == _config["enemies"].size()
	var options_visible := _show_archive and not boss
	slovozhor_phase_pick.visible = slovozhor
	_slovozhor_phase_label.visible = slovozhor
	mode_pick.visible = _show_archive and not boss
	_mode_label.visible = mode_pick.visible
	for control: Control in [pattern_pick, _pattern_label, difficulty_pick, _difficulty_label, _cheats]:
		control.visible = options_visible
	pattern_pick.disabled = sequential
	if options_visible and not sequential:
		for key: String in _config["enemies"][index]["patterns"]:
			_add_pattern(key, _config["patterns"][key]["name"])
	pattern_pick.select(0)
	if boss:
		_menu_guide.text = "Следи за пузырьками и тенью щупальца."
	elif _show_archive:
		_menu_guide.text = "От №1 к №3. Каждый противник использует свои атаки." if sequential else _config["enemies"][index]["role"]
	elif index == WEBWEAVER_INDEX:
		_menu_guide.text = "Уклоняйся от светящихся нитей и бей в глаз золотым клинком."
	elif index == PUTANIK_INDEX:
		_menu_guide.text = "Выходи из печатей и ищи проходы между чернильными строками."
	elif slovozhor:
		_menu_guide.text = "Верни буквы, похищенные Словожором."
	else:
		_menu_guide.text = "Один Кляксёныш. Три фазы по четыре словарных слова."


func _add_pattern(key: String, title: String) -> void:
	pattern_pick.add_item(title)
	pattern_pick.set_item_metadata(pattern_pick.item_count - 1, key)


func _boss_index() -> int:
	return enemy_pick.item_count - 1 if _show_archive else 1


func select_boss() -> void:
	select_encounter(_boss_index())


func select_slovozhor() -> void:
	select_encounter(SLOVOZHOR_INDEX)


func select_encounter(index: int) -> void:
	enemy_pick.select(index)
	_patterns_for(index)


func _start() -> void:
	if not _show_archive and enemy_pick.selected != _boss_index():
		match enemy_pick.selected:
			WEBWEAVER_INDEX:
				webweaver_requested.emit()
			PUTANIK_INDEX:
				putanik_requested.emit()
			SLOVOZHOR_INDEX:
				slovozhor_requested.emit(slovozhor_phase_pick.selected - 1)
			_:
				inkling_requested.emit()
		return
	var forced := String(pattern_pick.get_item_metadata(pattern_pick.selected))
	if enemy_pick.selected == _boss_index():
		boss_requested.emit(boss_phase_pick.selected - 1)
		return
	var sequential: bool = enemy_pick.selected == _config["enemies"].size()
	start_requested.emit(0 if sequential else enemy_pick.selected, difficulty_pick.selected,
		forced, sequential, immortal_toggle.button_pressed,
		hitbox_toggle.button_pressed, debug_toggle.button_pressed, mode_pick.selected)


func _build_battle() -> void:
	var navigation := HFlowContainer.new()
	battle.add_child(navigation)
	_button(navigation, "В лабораторию", menu_requested.emit)
	_button(navigation, "Перезапуск", restart_requested.emit)
	next = _button(navigation, "Следующий", next_requested.emit)
	opponent = _label(battle, "", 17)
	banner = Banner.new()
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	banner.custom_minimum_size.y = 142
	banner.clip_contents = true
	battle.add_child(banner)
	status = _label(battle, "", 15)
	status.custom_minimum_size.y = 22
	_middle = Control.new()
	_arena_height = maxf(192, float(_config["arena"]["height"]) + 8.0)
	_middle.custom_minimum_size.y = _arena_height
	battle.add_child(_middle)
	word_box = VBoxContainer.new()
	word_box.add_theme_constant_override("separation", 8)
	_middle.add_child(word_box)
	word_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt = WordLine.new()
	prompt.add_theme_font_size_override("normal_font_size", 31)
	word_box.add_child(prompt)
	letters = HFlowContainer.new()
	letters.alignment = FlowContainer.ALIGNMENT_CENTER
	word_box.add_child(letters)
	feedback = _label(word_box, "", 15)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power = _check(word_box, "Усиленный удар")
	power.toggled.connect(power_changed.emit)
	advance = _button(word_box, "Продолжить", action_requested.emit, true)
	arena = Arena.new()
	arena.clip_contents = true
	arena.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_middle.add_child(arena)
	arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vitals := HFlowContainer.new()
	vitals.add_theme_constant_override("h_separation", 16)
	battle.add_child(vitals)
	hp = _label(vitals, "", 17)
	light = _label(vitals, "", 17)
	hp.autowrap_mode = TextServer.AUTOWRAP_OFF
	light.autowrap_mode = TextServer.AUTOWRAP_OFF
	light.add_theme_color_override("font_color", GOLD)
	var control_slot := Control.new()
	control_slot.custom_minimum_size.y = 44
	battle.add_child(control_slot)
	controls = HFlowContainer.new()
	controls.alignment = FlowContainer.ALIGNMENT_CENTER
	control_slot.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var captions := {"left": "Влево", "up": "Вверх", "down": "Вниз", "right": "Вправо", "guard": "Щит"}
	var directions := {"left": Vector2i.LEFT, "up": Vector2i.UP, "down": Vector2i.DOWN, "right": Vector2i.RIGHT}
	for key: String in captions:
		var button := _button(controls, captions[key] if key == "guard" else "", Callable())
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = 82 if key == "guard" else 48
		button.tooltip_text = captions[key]
		if directions.has(key):
			button.icon = _arrow_icon(directions[key])
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_inputs[key] = button
	hunt_power = _check(battle, "Усилить удар · %s Света" % int(_config["light"]["powered_cost"]))
	hunt_power.toggled.connect(power_changed.emit)
	debug_text = _label(battle, "", 13)


func show_menu() -> void:
	menu.get_parent().show()
	battle.get_parent().hide()
	_fingers.clear()
	_veil.hide()


func show_battle(show_debug: bool) -> void:
	menu.get_parent().hide()
	battle.get_parent().show()
	debug_text.visible = show_debug
	show_word_box()
	next.hide()
	_middle.custom_minimum_size.y = _arena_height


func show_word_box() -> void:
	_fingers.clear()
	arena.hide()
	controls.hide()
	hunt_power.hide()
	status.add_theme_font_size_override("font_size", 15)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	word_box.show()


func question(data: Dictionary, snapshot_light: int, cost: int) -> void:
	_veil.hide()
	show_word_box()
	status.text = "Восстанови слово"
	prompt.display(data["word"], PALE)
	feedback.text = "Заполни пропуски слева направо." if data["answers"].size() > 1 else "Выбери пропущенную букву."
	advance.hide()
	power.show()
	power.set_pressed_no_signal(false)
	power.disabled = snapshot_light < cost
	power.text = "Усилить удар · %s Света" % cost
	for node: Node in letters.get_children():
		letters.remove_child(node)
		node.queue_free()
	for letter: String in data["options"]:
		var button := _button(letters, letter, answered.emit.bind(letter))
		button.custom_minimum_size = Vector2(58, 48)
		button.add_theme_font_size_override("font_size", 22)
	letters.show()


func update_question(task: Dictionary, entered: Array[String]) -> void:
	if word_box.visible:
		prompt.display_question(task["word"], entered)
	else:
		status.text = "%s   %d/%d" % [prompt.filled_mask(task["word"], entered), entered.size(), task["answers"].size()]


func transition(progress: float) -> void:
	_veil.show()
	_veil.modulate.a = sin(clampf(progress, 0.0, 1.0) * PI) * .97


func reveal(task: Dictionary, correct: bool, powered: bool) -> void:
	show_word_box()
	advance.hide()
	letters.hide()
	power.hide()
	prompt.restore_word(task)
	feedback.text = ("Свет усиливает удар." if powered else "Слово восстановлено.") if correct else "Правильно — %s" % task["fullWord"]
	status.text = "Удар рыцаря" if correct else "Готовься защищаться"


func defense(title: String) -> void:
	word_box.hide()
	hunt_power.hide()
	status.text = title
	arena.show()
	controls.show()


func hunt_question(data: Dictionary) -> void:
	_veil.hide()
	defense(data["word"])
	status.add_theme_font_size_override("font_size", 28)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hunt_power.set_pressed_no_signal(false)
	hunt_power.show()


func outcome(title: String, detail: String, can_advance: bool) -> void:
	show_word_box()
	status.text = ""
	prompt.display(title, RED if title == "Поражение" else GOLD)
	letters.hide()
	power.hide()
	feedback.text = detail
	next.visible = can_advance
	advance.text = "Следующий противник" if can_advance else "В лабораторию"
	advance.show()


func vitals(hero_hp: int, enemy_hp: int, max_enemy: int, current_light: int, max_light: int, enemy_name: String) -> void:
	hp.text = "Рыцарь  %s / %s" % [hero_hp, int(_config["hero"]["hp"])]
	opponent.text = "%s  ·  %s / %s" % [enemy_name, enemy_hp, max_enemy]
	light.text = "Свет Первой Буквы  %s / %s" % [current_light, max_light]
	hunt_power.disabled = current_light < int(_config["light"]["powered_cost"])


func _arrow_icon(direction: Vector2i) -> ImageTexture:
	var icon := Image.create_empty(17, 17, false, Image.FORMAT_RGBA8)
	var perpendicular := Vector2i(-direction.y, direction.x)
	for x: int in range(-6, 7):
		var half_width := 1 if x < 0 else 6 - x
		for y: int in range(-half_width, half_width + 1):
			var pixel := Vector2i(8, 8) + direction * x + perpendicular * y
			icon.set_pixel(pixel.x, pixel.y, PALE)
	return ImageTexture.create_from_image(icon)


func direction() -> Vector2:
	var x := float(_held("right") or Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))
	x -= float(_held("left") or Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A))
	var y := float(_held("down") or Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S))
	y -= float(_held("up") or Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W))
	return Vector2(x, y).limit_length()


func guard_held() -> bool:
	return _held("guard") or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_SPACE)


func _held(key: String) -> bool:
	return _fingers.values().has(key) or _inputs[key].button_pressed


func _input(event: InputEvent) -> void:
	if controls == null:
		return
	if not controls.is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_handle_direction_press(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		_set_finger(event.index, event.position)
		get_viewport().set_input_as_handled()


func _handle_direction_press(pointer: int, point: Vector2, pressed: bool) -> void:
	var tracked := _fingers.erase(pointer)
	if pressed:
		tracked = _set_finger(pointer, point) or tracked
	if tracked:
		get_viewport().set_input_as_handled()


func _set_finger(index: int, point: Vector2) -> bool:
	for key: String in _inputs:
		var button: Button = _inputs[key]
		if button.is_visible_in_tree() and button.get_global_rect().has_point(point):
			_fingers[index] = key
			return true
	if _fingers.has(index):
		_fingers[index] = ""
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_fingers.clear()


func _reflow() -> void:
	var width := minf(610, maxf(340, size.x - 36))
	menu.custom_minimum_size.x = width
	battle.custom_minimum_size.x = width


func _toggle_fullscreen() -> void:
	if OS.has_feature("web"):
		var browser := JavaScriptBridge.get_interface("window")
		if browser != null and browser.battleLabToggleFullscreen != null:
			browser.battleLabToggleFullscreen()
			return
	var window := get_window()
	window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func _label(parent: Control, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, listener: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 44
	if listener.is_valid():
		button.pressed.connect(listener)
	if primary:
		button.add_theme_color_override("font_color", Color("#291d28"))
		button.add_theme_color_override("font_hover_color", Color("#291d28"))
		button.add_theme_stylebox_override("normal", _style(GOLD, Color("#ffe4a8")))
		button.add_theme_stylebox_override("hover", _style(Color("#ffe3a3"), Color("#fff1c8")))
	parent.add_child(button)
	return button


func _check(parent: Control, caption: String) -> CheckButton:
	var button := CheckButton.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	parent.add_child(button)
	return button


func _picker(parent: Control, caption: String, items: Array) -> OptionButton:
	_label(parent, caption, 14)
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 43
	for item: String in items:
		picker.add_item(item)
	parent.add_child(picker)
	return picker


func _theme() -> Theme:
	var ui := Theme.new()
	ui.default_font_size = 16
	ui.set_color("font_color", "Label", PALE)
	ui.set_stylebox("panel", "PanelContainer", _style(Color("#181d30"), Color("#3d4968")))
	for widget: String in ["Button", "OptionButton", "CheckButton"]:
		ui.set_stylebox("normal", widget, _style(Color("#242d46"), Color("#55627f")))
		ui.set_stylebox("hover", widget, _style(Color("#303d5c"), Color("#9aaed1")))
		ui.set_stylebox("pressed", widget, _style(Color("#34314d"), GOLD))
		ui.set_stylebox("disabled", widget, _style(Color("#222437"), Color("#353b54")))
		ui.set_stylebox("focus", widget, _style(Color.TRANSPARENT, GOLD))
	return ui


func _style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style
