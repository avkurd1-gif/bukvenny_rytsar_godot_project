extends Control

const VIEW := Vector2i(1024, 576)
var navigation: Control
var title_slot: Control
var phase_slot: Control
var status_slot: Control
var vitals: Control
var debug_slot: Control
var touch: Control
var word_card: PanelContainer
var word_text: VBoxContainer
var word_actions: VBoxContainer
var _word_scroll: ScrollContainer

const PAD := {
	"up": Rect2(86, 394, 62, 58),
	"left": Rect2(18, 455, 62, 58),
	"down": Rect2(86, 455, 62, 58),
	"right": Rect2(154, 455, 62, 58),
	"guard": Rect2(875, 444, 129, 63),
}


func build() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	navigation = _slot(Rect2(443, 12, 561, 47))
	title_slot = _slot(Rect2(24, 12, 416, 31))
	phase_slot = _slot(Rect2(24, 41, 416, 23))
	status_slot = _slot(Rect2(470, 532, 530, 28))
	debug_slot = _slot(Rect2(24, 557, 976, 18))
	touch = _slot(Rect2(Vector2.ZERO, Vector2(VIEW)))
	vitals = _slot(Rect2(25, 532, 438, 27))

	word_card = PanelContainer.new()
	word_card.add_theme_stylebox_override("panel", _plate())
	_place(word_card, Rect2(225, 412, 574, 100))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	word_card.add_child(row)
	_word_scroll = ScrollContainer.new()
	_word_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_word_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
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
	_draw_chrome()


func _draw_chrome() -> void:
	_bar(Rect2(0, 0, VIEW.x, 70), Color("#0b1220e9"))
	_bar(Rect2(0, 70, VIEW.x, 1), Color("#70849a90"))
	_bar(Rect2(0, 527, VIEW.x, 49), Color("#0b1220e9"))
	_bar(Rect2(0, 527, VIEW.x, 1), Color("#70849a90"))


func set_word_mode(visible_now: bool, result := false) -> void:
	word_card.visible = visible_now
	word_card.position = Vector2(215, 306) if result else Vector2(225, 428)
	word_card.size = Vector2(594, 208) if result else Vector2(574, 92)
	_word_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if result else ScrollContainer.SCROLL_MODE_DISABLED
	_word_scroll.scroll_vertical = 0


func place_touch(key: String, button: Button) -> void:
	var rect: Rect2 = PAD[key]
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
