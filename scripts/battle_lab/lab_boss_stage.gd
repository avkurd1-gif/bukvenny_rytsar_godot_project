extends Control

const VIEW := Vector2i(1024, 576)
const PLAY_AREA := Rect2(90, 171, 844, 312)
const PORTRAIT_CONTROLS_HEIGHT := 146.0
const WordTiles := preload("res://scripts/battle_lab/lab_word_tiles.gd")
const PAD := ["left", "up", "down", "right"]

var navigation: Control
var title_slot: Control
var phase_slot: Control
var status_slot: Control
var vitals: Control
var debug_slot: Control
var touch: Control
var word_tiles: WordTiles
var answers_slot: Control
var power_slot: Control
var correction: Label
var word_card: PanelContainer
var word_text: VBoxContainer
var word_actions: VBoxContainer
var _word_scroll: ScrollContainer
var _portrait := false


func build() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(VIEW)
	navigation = _slot(Rect2(443, 12, 561, 47))
	title_slot = _slot(Rect2(24, 12, 416, 31))
	phase_slot = _slot(Rect2(24, 41, 416, 23))
	status_slot = _slot(Rect2(385, 528, 615, 27))
	debug_slot = _slot(Rect2(385, 555, 615, 19))
	touch = _slot(Rect2(Vector2.ZERO, Vector2(VIEW)))
	vitals = _slot(Rect2(385, 497, 615, 27))
	word_tiles = WordTiles.new()
	_place(word_tiles, WordTiles.ROW)
	word_tiles.hide()
	answers_slot = _slot(WordTiles.ANSWERS)
	power_slot = _slot(Rect2(24, 68, 218, 58))
	correction = Label.new()
	correction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	correction.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	correction.add_theme_color_override("font_color", Color("#f0a08d"))
	correction.add_theme_stylebox_override("normal", _plate())
	_place(correction, WordTiles.ANSWERS.grow_individual(0, -5, 0, -5))
	correction.hide()

	word_card = PanelContainer.new()
	word_card.add_theme_stylebox_override("panel", _plate())
	_place(word_card, Rect2(215, 284, 594, 194))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	word_card.add_child(row)
	_word_scroll = ScrollContainer.new()
	_word_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_word_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_word_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_word_scroll)
	word_text = VBoxContainer.new()
	word_text.alignment = BoxContainer.ALIGNMENT_CENTER
	word_text.size_flags_horizontal = SIZE_EXPAND_FILL
	word_text.size_flags_vertical = SIZE_EXPAND_FILL
	_word_scroll.add_child(word_text)
	word_actions = VBoxContainer.new()
	word_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	word_actions.add_theme_constant_override("separation", 1)
	row.add_child(word_actions)
	word_card.hide()
	_draw_chrome()


func _draw_chrome() -> void:
	_bar(Rect2(0, 0, VIEW.x, 70), Color("#0b1220e9"))
	_bar(Rect2(0, 70, VIEW.x, 1), Color("#70849a90"))
	_bar(Rect2(0, PLAY_AREA.end.y + 1, VIEW.x, VIEW.y - PLAY_AREA.end.y - 1), Color("#0b1220e9"))
	_bar(Rect2(0, PLAY_AREA.end.y + 1, VIEW.x, 1), Color("#70849a90"))


func show_result() -> void:
	word_tiles.clear_word()
	correction.hide()
	_word_scroll.scroll_vertical = 0
	word_card.show()


func fit(viewport_size: Vector2, portrait: bool) -> void:
	_portrait = portrait
	var extra_height := PORTRAIT_CONTROLS_HEIGHT if portrait else 0.0
	position = ((viewport_size - Vector2(VIEW.x, VIEW.y + extra_height)) * .5).max(Vector2.ZERO).round()
	var answers := Rect2(248, VIEW.y + 14, 528, 118) if portrait else WordTiles.ANSWERS
	answers_slot.position = answers.position
	answers_slot.size = answers.size
	correction.position = answers.position + Vector2(0, 5)
	correction.size = answers.size - Vector2(0, 10)
	correction.add_theme_font_size_override("font_size", 32 if portrait else 19)


func choice_size() -> Vector2:
	return Vector2(166, 118) if _portrait else Vector2(70, 58)


func place_touch(key: String, button: Button) -> void:
	var index := PAD.find(key)
	var rect := Rect2(184 + index * 168, VIEW.y + 14, 152, 118) if _portrait else Rect2(24 + index * 84, 493, 76, 72)
	button.custom_minimum_size = rect.size
	button.position = rect.position
	button.size = rect.size


func _slot(rect: Rect2) -> Control:
	var slot := Control.new()
	_place(slot, rect)
	return slot


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	control.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(control)


func _bar(rect: Rect2, tint: Color) -> void:
	var bar := ColorRect.new()
	bar.color = tint
	_place(bar, rect)
	move_child(bar, 0)


func _plate() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101827ed")
	style.border_color = Color("#526071")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(7)
	return style
