extends CanvasLayer

signal action_pressed
signal pause_pressed
signal restart_pressed

@export var objective_text := "Иди по дороге к таверне"

const WalkLayout := preload("res://scripts/exploration_walk/walk_hud_layout.gd")
const PANEL_BG := Color("#21212edb")
const OUTLINE := Color("#a38c714f")
const GOLD := Color("#eee0bc")
const PAD_KEYS := {
	&"up": Vector2(0, -1), &"down": Vector2(0, 1),
	&"left": Vector2(-1, 0), &"right": Vector2(1, 0),
}

# Иконки рисуются кодом: встроенный шрифт Godot не содержит стрелок и «Ⅱ»,
# в веб-сборке на таких кнопках появлялись рамки с кодами символов.
class WalkIcon extends Control:
	var kind: StringName = &"up"
	var tint := Color("#eee0bc")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var centre := size * .5
		var r := minf(size.x, size.y) * .36
		if kind == &"pause":
			var bar := Vector2(r * .52, r * 1.7)
			draw_rect(Rect2(centre + Vector2(-r * .78, -r * .85), bar), tint)
			draw_rect(Rect2(centre + Vector2(r * .26, -r * .85), bar), tint)
			return
		var turn := {&"up": 0.0, &"right": PI * .5, &"down": PI, &"left": -PI * .5}
		var arrow := PackedVector2Array([
			Vector2(0.0, -r), Vector2(r * .95, r * .12), Vector2(r * .40, r * .12),
			Vector2(r * .40, r), Vector2(-r * .40, r), Vector2(-r * .40, r * .12),
			Vector2(-r * .95, r * .12),
		])
		var angle: float = turn.get(kind, 0.0)
		for i in arrow.size():
			arrow[i] = centre + arrow[i].rotated(angle)
		draw_colored_polygon(arrow, tint)


var pointers: Dictionary = {}
var drag_ids: Dictionary = {}
var targets: Dictionary = {}
var touch_axis := Vector2.ZERO
var notice_remaining := 0.0
var blocked := false
var finished := false
var display_unit := 1.0

var interface: Control
var objective: PanelContainer
var objective_title: Label
var goal: Label
var notice_panel: PanelContainer
var notice: Label
var action_label: Label
var _action_available := false
var pause_label: Label
var dimmer: ColorRect
var modal: PanelContainer
var modal_title: Label
var modal_body: Label
var continue_button: Button
var retry_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	interface = Control.new()
	interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(interface)

	objective = _panel()
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective.add_child(stack)
	objective_title = _label("Тихий Брод", GOLD)
	stack.add_child(objective_title)
	goal = _label(objective_text, Color("#ded7d3"))
	goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(goal)

	notice_panel = _panel()
	notice = _label("", Color("#eee4d7"))
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_panel.add_child(notice)
	notice_panel.hide()

	for key: StringName in PAD_KEYS:
		_add_target(key, "")
		_attach_icon(key)
	action_label = _add_target(&"action", "")
	action_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pause_label = _add_target(&"pause", "")
	_attach_icon(&"pause")
	set_action("")

	dimmer = ColorRect.new()
	dimmer.color = Color("#11111abc")
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.add_child(center)
	modal = PanelContainer.new()
	_style(modal, false)
	center.add_child(modal)
	var menu := VBoxContainer.new()
	modal.add_child(menu)
	modal_title = _label("Пауза", GOLD)
	modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(modal_title)
	modal_body = _label("Продолжи путь, когда будешь готов.", Color("#ded7d3"))
	modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	modal_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu.add_child(modal_body)
	continue_button = Button.new()
	continue_button.text = "Продолжить"
	continue_button.pressed.connect(pause_pressed.emit)
	menu.add_child(continue_button)
	retry_button = Button.new()
	retry_button.text = "Начать заново"
	retry_button.pressed.connect(restart_pressed.emit)
	menu.add_child(retry_button)
	dimmer.hide()

	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if not blocked and notice_remaining > 0.0:
		notice_remaining -= delta
		if notice_remaining <= 0.0:
			notice_panel.hide()


func set_goal(value: String) -> void:
	goal.text = value


func set_action(value: String, available := false) -> void:
	targets[&"action"].visible = not value.is_empty()
	if action_label.text == value and _action_available == available:
		return
	action_label.text = value
	_action_available = available
	_style(targets[&"action"], available)
	if available:
		notice_remaining = 0.0
		notice_panel.hide()


func show_notice(value: String, seconds := 4.6) -> void:
	notice.text = value
	notice_remaining = seconds
	notice_panel.show()


func show_menu(as_finished: bool, open: bool) -> void:
	blocked = open
	finished = as_finished
	_clear_touch()
	dimmer.visible = open
	modal_title.text = "Ты у таверны" if as_finished else "Пауза"
	modal_body.text = "Чернила отступили, и дорога открылась." if as_finished else "Продолжи путь, когда будешь готов."
	continue_button.visible = not as_finished
	if open:
		(retry_button if as_finished else continue_button).grab_focus()


func axis() -> Vector2:
	var horizontal := float(_key_down(KEY_D, KEY_RIGHT)) - float(_key_down(KEY_A, KEY_LEFT))
	var vertical := float(_key_down(KEY_S, KEY_DOWN)) - float(_key_down(KEY_W, KEY_UP))
	return (touch_axis + Vector2(horizontal, vertical)).limit_length()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			pause_pressed.emit()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode in [KEY_E, KEY_ENTER] and not blocked:
			if _action_available:
				action_pressed.emit()
			get_viewport().set_input_as_handled()
		return
	if blocked:
		if event is InputEventScreenTouch and event.pressed:
			if continue_button.visible and continue_button.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				pause_pressed.emit()
			elif retry_button.visible and retry_button.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				restart_pressed.emit()
		return
	if event is InputEventScreenTouch:
		_pointer(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag and drag_ids.has(event.index):
		_move_pointer(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_pointer(-1, event.position, event.pressed)
	elif event is InputEventMouseMotion and drag_ids.has(-1):
		_move_pointer(-1, event.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(interface):
		_clear_touch()


func _pointer(id: int, point: Vector2, pressed: bool) -> void:
	if not pressed:
		if drag_ids.erase(id):
			pointers.erase(id)
			_update_touch()
			get_viewport().set_input_as_handled()
		return
	var target := _hit(point)
	match target:
		&"action":
			if _action_available:
				action_pressed.emit()
		&"pause":
			pause_pressed.emit()
		&"":
			return
		_:
			drag_ids[id] = true
			pointers[id] = target
			_update_touch()
	get_viewport().set_input_as_handled()


func _move_pointer(id: int, point: Vector2) -> void:
	var target := _hit(point)
	if PAD_KEYS.has(target):
		pointers[id] = target
	else:
		pointers.erase(id)
	_update_touch()
	get_viewport().set_input_as_handled()


func _hit(point: Vector2) -> StringName:
	for key: StringName in targets:
		var panel := targets[key] as PanelContainer
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(point):
			return key
	return &""


func _update_touch() -> void:
	touch_axis = Vector2.ZERO
	for key: StringName in PAD_KEYS:
		var on := key in pointers.values()
		_style(targets[key], on)
		if on:
			touch_axis += PAD_KEYS[key]
	touch_axis = touch_axis.limit_length()


func _clear_touch() -> void:
	drag_ids.clear()
	pointers.clear()
	if not targets.is_empty():
		_update_touch()


func _add_target(key: StringName, caption: String) -> Label:
	var panel := _panel()
	var label := _label(caption, GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(label)
	targets[key] = panel
	return label


func _attach_icon(key: StringName) -> void:
	var icon := WalkIcon.new()
	icon.kind = key
	icon.tint = GOLD
	(targets[key] as PanelContainer).add_child(icon)


func _label(value: String, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", tint)
	return label


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style(panel, false)
	interface.add_child(panel)
	return panel


func _style(panel: PanelContainer, active: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#5d493cde") if active else PANEL_BG
	style.border_color = Color("#d4aa7a") if active else OUTLINE
	style.set_border_width_all(maxi(1, roundi(display_unit)))
	style.set_corner_radius_all(roundi(6.0 * display_unit))
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 7.0 * display_unit)
	panel.add_theme_stylebox_override("panel", style)


func _layout() -> void:
	if not is_inside_tree():
		return
	var size := get_viewport().get_visible_rect().size
	var portrait := size.x < size.y
	display_unit = WalkLayout.scale_for(size)
	var margin := 15.0 * display_unit
	var pad_base := WalkLayout.pad_origin(size, display_unit)
	for key: StringName in PAD_KEYS:
		var panel := targets[key] as PanelContainer
		var arrow := panel.get_child(0) as Label
		arrow.add_theme_font_size_override("font_size", roundi(24.0 * display_unit))
		_style(panel, key in pointers.values())
		var cell := WalkLayout.pad_tile(key, display_unit)
		panel.position = pad_base + cell.position
		panel.size = cell.size

	objective.position = Vector2(margin, margin)
	objective.size = Vector2((308.0 if portrait else 320.0) * display_unit, 63.0 * display_unit)
	objective_title.add_theme_font_size_override("font_size", roundi(25.0 * display_unit))
	goal.add_theme_font_size_override("font_size", roundi(15.0 * display_unit))
	_style(objective, false)

	var action := targets[&"action"] as PanelContainer
	action_label.add_theme_font_size_override("font_size", roundi(19.0 * display_unit))
	_style(action, _action_available)
	var prompt := WalkLayout.prompt_rect(size, display_unit)
	action.position = prompt.position
	action.size = prompt.size

	var pause := targets[&"pause"] as PanelContainer
	var pause_width := 49.0 * display_unit
	pause_label.add_theme_font_size_override("font_size", roundi(21.0 * display_unit))
	pause.position = Vector2(size.x - margin - pause_width, margin)
	pause.size = Vector2.ONE * pause_width
	_style(pause, false)

	notice.add_theme_font_size_override("font_size", roundi(16.0 * display_unit))
	var notice_width := minf(size.x - margin * 2.0, 580.0 * display_unit)
	notice_panel.position = Vector2((size.x - notice_width) * 0.5, prompt.position.y - 58.0 * display_unit)
	notice_panel.size = Vector2(notice_width, 51.0 * display_unit)
	_style(notice_panel, false)

	modal.custom_minimum_size.x = minf(size.x - margin * 2.0, 365.0 * display_unit)
	_style(modal, false)
	modal_title.add_theme_font_size_override("font_size", roundi(30.0 * display_unit))
	modal_body.add_theme_font_size_override("font_size", roundi(17.0 * display_unit))
	for button: Button in [continue_button, retry_button]:
		button.custom_minimum_size.y = 49.0 * display_unit
		button.add_theme_font_size_override("font_size", roundi(16.0 * display_unit))
		button.focus_mode = Control.FOCUS_ALL


func _key_down(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)
