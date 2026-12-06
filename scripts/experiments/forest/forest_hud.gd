extends "res://scripts/battle_lab/inkling_hud.gd"

signal continued

const SHORE_ART := preload("res://assets/battle_lab/backdrops/black-lake.webp")

var _heading: Label
var _goal: Label
var _return: Button
var _chapter: Control
var _line: Label
var _continue: Button


func build() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_direction_pad()
	_dpad.position.y = 413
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


func show_chapter(line: String, action: String) -> void:
	_heading.hide()
	_goal.hide()
	_dpad.hide()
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
