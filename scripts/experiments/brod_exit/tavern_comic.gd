extends "res://scripts/battle_lab/blank_comic.gd"

const KnightStyle := preload("res://scripts/battle_lab/knight_style.gd")
const BACKDROP := preload("res://assets/battle_lab/backdrops/brod-tavern-comic.webp")
const KNIGHT := preload("res://assets/battle_lab/fighters/knight/profile.png")
const INKLING := preload("res://assets/battle_lab/fighters/blot/front.png")
const PAGES := "res://data/battle_lab/brod_tavern_comic.json"

var _pages: Array
var _page := 0
var _title: Label
var _narrative: RichTextLabel
var _next: Button
var _hero: TextureRect
var _enemy: TextureRect
var _sign: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pages = JSON.parse_string(FileAccess.get_file_as_string(PAGES))
	var paper := ColorRect.new()
	paper.color = Color("#101522")
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layout)
	var art := Control.new()
	art.clip_contents = true
	art.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(art)
	var backdrop := _image(art, BACKDROP, Rect2(0, 0, 1, 1))
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hero = _image(art, _idle(KnightStyle.texture(KNIGHT)), Rect2(.19, .35, .33, .65))
	_enemy = _image(art, _idle(INKLING), Rect2(.51, .42, .32, .60))
	_sign = Label.new()
	_sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign.add_theme_font_size_override("font_size", 31)
	_sign.add_theme_color_override("font_outline_color", Color("#201420"))
	_sign.add_theme_constant_override("outline_size", 8)
	_place(_sign, Rect2(.11, .08, .31, .19))
	art.add_child(_sign)

	var body := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + edge, 14)
	layout.add_child(body)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	body.add_child(stack)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 23)
	_title.add_theme_color_override("font_color", Color("#efca8d"))
	stack.add_child(_title)
	_narrative = RichTextLabel.new()
	_narrative.bbcode_enabled = true
	_narrative.custom_minimum_size.y = 122
	_narrative.add_theme_font_size_override("normal_font_size", 16)
	_narrative.add_theme_font_size_override("bold_font_size", 16)
	stack.add_child(_narrative)
	var actions := HFlowContainer.new()
	stack.add_child(actions)
	_button(actions, "Далее", _advance)
	_next = actions.get_child(0) as Button
	_button(actions, "В лабораторию", lab_requested.emit)
	_show_page()


func _show_page() -> void:
	var frame: Dictionary = _pages[_page]
	_title.text = frame["title"]
	_narrative.text = frame["text"]
	_sign.text = frame.get("sign", "")
	_hero.modulate = Color("#ffdb93") if frame.get("art") == "gold" else Color.WHITE
	_enemy.visible = frame.get("art") == "encounter"
	_next.text = "Идти к выходу" if _page == _pages.size() - 1 else "Далее"


func _advance() -> void:
	if _page == _pages.size() - 1:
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


func _idle(texture: Texture2D) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(0, 0, 192, 152)
	atlas.filter_clip = true
	return atlas


func _image(parent: Control, texture: Texture2D, rect: Rect2) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(node, rect)
	parent.add_child(node)
	return node


func _place(control: Control, rect: Rect2) -> void:
	control.anchor_left = rect.position.x
	control.anchor_top = rect.position.y
	control.anchor_right = rect.end.x
	control.anchor_bottom = rect.end.y
