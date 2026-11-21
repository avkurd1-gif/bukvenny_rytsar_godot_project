extends Control
## Одна сцена для ВСЕХ временных комиксов.
## Позже просто кладите PNG в assets/comics/<ID>/frame_001.png и т. д.

const DATA_PATH: String = "res://letter_knight_story_addon/data/comic_segments.json"
const ART_ROOT: String = "res://letter_knight_story_addon/assets/comics/"

var page_index: int = 0
var frames: Array = []
var heading: String = "КОМИКС"
var segment_id: String = ""
var title_label: Label
var count_label: Label
var description_label: Label
var art_label: Label
var art_texture: TextureRect
var back_button: Button
var next_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_data()
	_build_ui()
	_show_page()


func _load_data() -> void:
	segment_id = StoryFlow.get_current_comic_id()
	if segment_id.is_empty():
		segment_id = "ep1_intro" # позволяет проверять сцену через F6
	if not FileAccess.file_exists(DATA_PATH):
		push_error("Не найден файл с заглушками: " + DATA_PATH)
		frames = [{"text": "Создайте файл comic_segments.json."}]
		return
	var raw_text: String = FileAccess.get_file_as_string(DATA_PATH)
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		frames = [{"text": "Ошибка формата comic_segments.json."}]
		return
	var segment: Variant = (parsed as Dictionary).get(segment_id, {})
	if not (segment is Dictionary):
		segment = {}
	heading = str((segment as Dictionary).get("title", segment_id))
	frames = (segment as Dictionary).get("frames", [])
	if frames.is_empty():
		frames = [{"text": "Для этого сегмента ещё нет кадров."}]


func _make_label(text_value: String, font_size: int) -> Label:
	var result: Label = Label.new()
	result.text = text_value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", Color("e6d7bd"))
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return result


func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = Color("0c0e14")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	title_label = _make_label(heading, 29)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title_label)

	var art_panel: PanelContainer = PanelContainer.new()
	art_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var art_style: StyleBoxFlat = StyleBoxFlat.new()
	art_style.bg_color = Color("181921")
	art_style.border_color = Color("8c7256")
	art_style.set_border_width_all(2)
	art_panel.add_theme_stylebox_override("panel", art_style)
	column.add_child(art_panel)

	var art_box: Control = Control.new()
	art_box.custom_minimum_size = Vector2(320, 170)
	art_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_panel.add_child(art_box)

	art_texture = TextureRect.new()
	art_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_box.add_child(art_texture)

	art_label = _make_label("ЗДЕСЬ БУДЕТ РИСУНОК КОМИКСА", 25)
	art_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	art_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_box.add_child(art_label)

	var text_panel: PanelContainer = PanelContainer.new()
	var text_style: StyleBoxFlat = StyleBoxFlat.new()
	text_style.bg_color = Color("28221d")
	text_style.border_color = Color("6c5440")
	text_style.set_border_width_all(1)
	text_style.set_content_margin_all(15)
	text_panel.add_theme_stylebox_override("panel", text_style)
	column.add_child(text_panel)

	description_label = _make_label("", 20)
	description_label.custom_minimum_size = Vector2(0, 95)
	text_panel.add_child(description_label)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	column.add_child(controls)

	back_button = Button.new()
	back_button.text = "НАЗАД"
	back_button.custom_minimum_size = Vector2(145, 45)
	controls.add_child(back_button)
	back_button.pressed.connect(_go_back)

	count_label = _make_label("", 16)
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_child(count_label)

	next_button = Button.new()
	next_button.text = "ДАЛЬШЕ"
	next_button.custom_minimum_size = Vector2(210, 45)
	controls.add_child(next_button)
	next_button.pressed.connect(_go_next)


func _show_page() -> void:
	page_index = clampi(page_index, 0, frames.size() - 1)
	var entry: Dictionary = frames[page_index]
	title_label.text = heading
	count_label.text = "КАДР %d / %d" % [page_index + 1, frames.size()]
	description_label.text = str(entry.get("text", ""))
	back_button.disabled = page_index <= 0
	next_button.text = "К СЛЕДУЮЩЕЙ СЦЕНЕ" if page_index == frames.size() - 1 else "СЛЕДУЮЩИЙ КАДР"

	var image_path: String = "%s%s/frame_%03d.png" % [ART_ROOT, segment_id, page_index + 1]
	if ResourceLoader.exists(image_path):
		var resource: Resource = load(image_path)
		if resource is Texture2D:
			art_texture.texture = resource as Texture2D
			art_texture.visible = true
			art_label.visible = false
			return

	art_texture.texture = null
	art_texture.visible = false
	art_label.visible = true
	art_label.text = "МЕСТО ДЛЯ КАДРА %d\n%s\n\n%s" % [page_index + 1, segment_id, image_path]


func _go_back() -> void:
	if page_index > 0:
		page_index -= 1
		_show_page()


func _go_next() -> void:
	if page_index < frames.size() - 1:
		page_index += 1
		_show_page()
	elif StoryFlow.story_active:
		StoryFlow.finish_comic_segment()
	else:
		StoryFlow.return_to_demo_menu()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_RIGHT:
			_go_next()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_LEFT:
			_go_back()
			get_viewport().set_input_as_handled()
