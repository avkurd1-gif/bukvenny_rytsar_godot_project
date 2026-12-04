extends "res://scripts/battle_lab/inkling_hud.gd"

signal epilogue_advanced

const TILE_SIZE := Vector2(40, 42)
const TILE_STEP := 46.0
const TILE_CENTER := Vector2(512, 97)
const ANSWER_AREA := Rect2(780, 68, 228, 58)
const CRIMSON := Color("#f0a08d")

var _enemy_hp: Label
var _enemy_meter: ProgressBar
var _hint: Label
var _wave_caption: Label
var _correction: Label
var _template := false
var _slots: Array[String] = []
var _lit: Dictionary = {}
var _normal_hint := ""
var _attack_hint := ""
var _comic: Control
var _comic_title: Label
var _comic_body: Label
var _comic_next: Button


func build() -> void:
	super.build()
	_letters.reparent(self, false)
	_letters.position = ANSWER_AREA.position
	_letters.size = ANSWER_AREA.size
	_letters.add_theme_constant_override("separation", 8)
	_correction = _label("", 19, CRIMSON, HORIZONTAL_ALIGNMENT_CENTER)
	_correction.add_theme_stylebox_override("normal", _plate(Color("#101827ed"), EDGE, 8))
	_place(_correction, ANSWER_AREA.grow_individual(0, -5, 0, -5))
	_correction.hide()
	for button: Button in _buttons.values():
		button.size = Vector2(69, 69)
	_phase.position = Vector2(282, 1)
	_phase.size = Vector2(360, 40)
	_phase.add_theme_font_size_override("font_size", 22)
	_progress.position = Vector2(282, 36)
	_progress.size = Vector2(360, 23)
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress.add_theme_font_size_override("font_size", 16)
	_enemy_hp = _label("Словожор", 17, PALE, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_enemy_hp, Rect2(655, 8, 193, 26))
	_enemy_meter = ProgressBar.new()
	_enemy_meter.show_percentage = false
	_enemy_meter.add_theme_stylebox_override("background", _plate(Color("#32262e"), Color.TRANSPARENT))
	_enemy_meter.add_theme_stylebox_override("fill", _plate(Color("#b35351"), Color.TRANSPARENT))
	_place(_enemy_meter, Rect2(680, 43, 168, 7))
	_hint = _label("", 18, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_hint, Rect2(245, 532, 735, 34))
	_hint.hide()
	_wave_caption = _wave.get_child(1) as Label
	_wave.position.x = 267
	_wave.size.x = 490
	_make_comic()


func refresh_boss(health: int, maximum: int, boss_hp: int, boss_maximum: int, phase: int,
		progress: int, goal: int, phase_name: String) -> void:
	_meter.max_value = maximum
	_meter.value = health
	_hp.text = "Рыцарь  %d / %d" % [health, maximum]
	_phase.text = "%s · %s" % [["I", "II", "III"][phase], phase_name]
	_progress.text = "Слова фазы  %d / %d" % [progress, goal]
	_enemy_meter.max_value = boss_maximum
	_enemy_meter.value = boss_hp
	_enemy_hp.text = "Словожор  %d / %d" % [boss_hp, boss_maximum]


func present_template(values: Array[String], hint: String) -> void:
	_word_panel.hide()
	show_settle()
	_template = true
	_slots = values.duplicate()
	_lit.clear()
	_set_hint(hint)
	queue_redraw()


func present_choice(values: Array[String], options: Array) -> void:
	present_template(values, "")
	_show_choices(options, Vector2(70, 58))


func reveal_choice(values: Array[String], slot: int, correction_time := 0.0) -> void:
	_letters.hide()
	sync_slots(values, slot)
	if correction_time > 0.0:
		_lit[slot] = correction_time
		_correction.text = "Верная буква — %s" % values[slot]
		_correction.show()


func sync_slots(values: Array[String], added := -1) -> void:
	_slots = values.duplicate()
	if added >= 0:
		_lit[added] = .64
	queue_redraw()


func slot_point(slot: int) -> Vector2:
	return TILE_CENTER + Vector2((slot - (_slots.size() - 1) * .5) * TILE_STEP, 0)


func allow_collection(hint: String) -> void:
	_dpad.show()
	_set_hint(hint)


func show_settle() -> void:
	super.show_settle()
	_attack_hint = ""
	_letters.hide()
	if _hint != null:
		_hint.hide()
	if _correction != null:
		_correction.hide()


func show_defense() -> void:
	super.show_defense()
	_correction.hide()
	_wave_caption.text = "УКЛОНЯЙСЯ"


func show_attack_hint(hint: String) -> void:
	_attack_hint = hint
	if _wave.visible:
		_wave_caption.text = hint
	elif _hint.text == _normal_hint:
		_hint.text = hint


func clear_attack_hint() -> void:
	_wave_caption.text = "УКЛОНЯЙСЯ"
	if _hint.visible and _hint.text == _attack_hint:
		_set_hint(_normal_hint)
	_attack_hint = ""


func show_pickup_pause() -> void:
	_hint.text = "Ложная буква · подбор приостановлен"
	_hint.add_theme_color_override("font_color", CRIMSON)


func restore_collection_hint() -> void:
	_set_hint(_normal_hint)
	if not _attack_hint.is_empty():
		_hint.text = _attack_hint


func hide_template() -> void:
	_template = false
	_hint.hide()
	_lit.clear()
	queue_redraw()


func show_interlude(title: String, hint: String) -> void:
	_show_panel(title, hint, GOLD)


func show_epilogue(title: String, body: String, last: bool) -> void:
	hide_template()
	show_for_intro()
	_comic_title.text = title
	_comic_body.text = body
	_comic_next.text = "К итогу боя" if last else "Дальше"
	_comic.show()


func hide_epilogue() -> void:
	_comic.hide()


func _set_hint(hint: String) -> void:
	_normal_hint = hint
	_hint.text = hint
	_hint.add_theme_color_override("font_color", MUTED)
	_hint.visible = not hint.is_empty()


func _process(delta: float) -> void:
	if _lit.is_empty():
		return
	for slot: int in _lit.keys():
		_lit[slot] -= delta
		if _lit[slot] <= 0.0:
			_lit.erase(slot)
	queue_redraw()


func _draw() -> void:
	if not _template:
		return
	var font := ThemeDB.fallback_font
	var size := TILE_STEP * (_slots.size() - 1) + TILE_SIZE.x + 17.0
	var card := Rect2(TILE_CENTER - Vector2(size / 2.0, 27), Vector2(size, 54))
	draw_rect(card, Color("#0c1421de"))
	for index: int in _slots.size():
		var point := slot_point(index)
		var tile := Rect2(point - TILE_SIZE * .5, TILE_SIZE)
		var glow := float(_lit.get(index, 0.0))
		draw_rect(tile, Color("#552c23") if glow > .0 else Color("#201f2a"))
		draw_rect(tile, GOLD if glow > .0 else EDGE, false)
		var letter := _slots[index]
		if letter.is_empty():
			draw_line(point + Vector2(-7, 9), point + Vector2(7, 9), Color("#918779"), 1.5)
		else:
			var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			draw_string(font, point + Vector2(-width * .5, 9.0), letter, HORIZONTAL_ALIGNMENT_LEFT,
				-1, 26, GOLD if glow > .0 else PALE)


func _make_comic() -> void:
	_comic = Control.new()
	_place(_comic, Rect2(0, 0, 1024, 576))
	_comic.mouse_filter = MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color("#0b101aba")
	veil.size = _comic.size
	_comic.add_child(veil)
	var card := PanelContainer.new()
	card.position = Vector2(211, 166)
	card.size = Vector2(602, 245)
	card.add_theme_stylebox_override("panel", _plate(Color("#121725f6"), EDGE, 23))
	_comic.add_child(card)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	_comic_title = _label("", 30, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(_comic_title)
	_comic_body = _label("", 22, PALE, HORIZONTAL_ALIGNMENT_CENTER)
	_comic_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_comic_body)
	_comic_next = _button("Дальше", 19)
	_comic_next.custom_minimum_size = Vector2(182, 47)
	_comic_next.size_flags_horizontal = SIZE_SHRINK_CENTER
	_comic_next.pressed.connect(epilogue_advanced.emit)
	column.add_child(_comic_next)
	_comic.hide()
