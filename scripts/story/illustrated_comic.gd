extends "res://scripts/battle_lab/blank_comic.gd"

var pages: Array[String] = []
var final_action := "Продолжить"
var _page := 0
var _art: TextureRect
var _next: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var paper := ColorRect.new()
	paper.color = Color("#101321")
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)

	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layout)

	_art = TextureRect.new()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(_art)

	var actions := HFlowContainer.new()
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	layout.add_child(actions)
	_button(actions, "Далее", _advance)
	_next = actions.get_child(0) as Button
	_button(actions, "Полный экран", fullscreen_requested.emit)
	_button(actions, "В лабораторию", lab_requested.emit)
	_show_page()


func _show_page() -> void:
	var page_path := pages[_page]
	var art := Image.new()
	if art.load_webp_from_buffer(FileAccess.get_file_as_bytes(page_path)) == OK:
		_art.texture = ImageTexture.create_from_image(art)
	else:
		_art.texture = null
		push_error("Could not load comic page: " + page_path)
	_next.text = final_action if _page == pages.size() - 1 else "Далее"


func _advance() -> void:
	if _next.disabled:
		return
	if _page == pages.size() - 1:
		_next.disabled = true
		continued.emit()
	else:
		_page += 1
		_show_page()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			lab_requested.emit()
		KEY_ENTER, KEY_SPACE, KEY_E:
			get_viewport().set_input_as_handled()
			_advance()
