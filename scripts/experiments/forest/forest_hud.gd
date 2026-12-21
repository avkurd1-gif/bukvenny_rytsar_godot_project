extends "res://scripts/battle_lab/inkling_hud.gd"

signal continued
signal destination_pressed

const SHORE_ART := preload("res://assets/battle_lab/backdrops/black-lake.webp")
const WalkLayout := preload("res://scripts/exploration_walk/walk_hud_layout.gd")

var _heading: Label
var _goal: Label
var _return: Button
var _chapter: Control
var _line: Label
var _continue: Button
var _destination: Button


func build() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_direction_pad()
	_destination = _button("", 19)
	_destination.focus_mode = FOCUS_NONE
	_destination.add_theme_color_override("font_disabled_color", PALE)
	_destination.add_theme_stylebox_override("disabled", _plate(Color("#202a3af4"), EDGE, 9))
	_destination.pressed.connect(destination_pressed.emit)
	add_child(_destination)
	_destination.hide()
	resized.connect(_layout_walk_controls)
	_layout_walk_controls()
	_heading = _label("Тёмный лес", 28, Color("#ede6d9"))
	_heading.add_theme_color_override("font_shadow_color", Color("#15191c"))
	_heading.add_theme_constant_override("shadow_offset_y", 2)
	_place(_heading, Rect2(29, 17, 450, 41))
	_goal = _label("Следуй по тропе к Чёрному озеру", 18, Color("#e3dce2"))
	_goal.add_theme_color_override("font_shadow_color", Color("#15191c"))
	_goal.add_theme_constant_override("shadow_offset_y", 2)
	_place(_goal, Rect2(31, 57, 580, 30))
	_return = _button("Battle Lab", 16)
	_return.pressed.connect(lab_requested.emit)
	_place(_return, Rect2(874, 24, 126, 48))
	_build_chapter()


func show_trail(after_battle: bool) -> void:
	_chapter.hide()
	_heading.text = "Чёрное озеро" if after_battle else "Тёмный лес"
	_goal.text = "Пройди вдоль берега к тропе в Светлогорье" if after_battle else "Следуй по тропе к Чёрному озеру"
	_heading.show()
	_goal.show()
	_return.show()
	_dpad.show()


func set_destination(caption: String, available := false) -> void:
	if _stick:
		caption = caption.trim_suffix("   [E]")
	if _destination.text != caption or _destination.disabled == available:
		_destination.text = caption
		_destination.disabled = not available
	_destination.visible = not caption.is_empty()


func _input(event: InputEvent) -> void:
	if is_instance_valid(_destination) and _destination.is_visible_in_tree() and not _destination.disabled:
		if event is InputEventScreenTouch and event.pressed and _destination.get_global_rect().has_point(event.position):
			destination_pressed.emit()
			get_viewport().set_input_as_handled()
			return
	super._input(event)


func _layout_walk_controls() -> void:
	var screen := get_viewport_rect().size
	var unit := WalkLayout.scale_for(screen)
	if _stick:
		_stick.four_way = true
		_stick.fit(screen, unit)
	else:
		_dpad.position = WalkLayout.pad_origin(screen, unit)
	for direction_name: String in _buttons:
		var button := _buttons[direction_name] as Button
		var tile := WalkLayout.pad_tile(direction_name, unit)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", roundi(23.0 * unit))
		button.position = tile.position
		button.size = tile.size
	var frame := WalkLayout.prompt_rect(screen, unit)
	_destination.add_theme_font_size_override("font_size", roundi(19.0 * unit))
	_destination.position = frame.position
	_destination.size = frame.size


func set_story_goal(title: String, goal: String) -> void:
	_heading.text = title
	_goal.text = goal
	_return.text = "Главное меню"


func show_chapter(line: String, action: String) -> void:
	_heading.hide()
	_goal.hide()
	_dpad.hide()
	_destination.hide()
	_touches.clear()
	_return.hide()
	_line.text = line
	_continue.text = action
	_continue.release_focus()
	_chapter.show()


func _build_chapter() -> void:
	_chapter = Control.new()
	_chapter.mouse_filter = MOUSE_FILTER_STOP
	_place(_chapter, Rect2(0, 0, 1024, 576))
	var dark := ColorRect.new()
	dark.color = Color("#0c111a")
	dark.size = Vector2(1024, 576)
	_chapter.add_child(dark)
	var image := TextureRect.new()
	image.texture = SHORE_ART
	image.texture_filter = TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.position = Vector2(26, 19)
	image.size = Vector2(972, 365)
	_chapter.add_child(image)
	var subtitle := _label("ЧЁРНОЕ ОЗЕРО", 18, Color("#dbc298"))
	subtitle.position = Vector2(49, 400)
	_chapter.add_child(subtitle)
	_line = _label("", 23, Color("#e9e9ee"))
	_line.position = Vector2(49, 431)
	_line.size = Vector2(920, 60)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chapter.add_child(_line)
	_continue = _button("", 19)
	_continue.position = Vector2(713, 505)
	_continue.size = Vector2(260, 48)
	_continue.pressed.connect(continued.emit)
	_chapter.add_child(_continue)
	_chapter.hide()
