extends "res://scripts/battle_lab/slovozhor_hud.gd"

signal camera_requested
signal settings_changed(open: bool)

const SETTINGS_ART := preload("res://scripts/experiments/slovozhor_diorama/settings_enamel.png")

const MagicDial := preload("res://scripts/experiments/slovozhor_diorama/magic_clock.png")
const SECTOR := 4
const MARKS := 12
const DIAL_SIZE := 174.0
const STAGES := ["I", "II", "III"]

var _gear := Button.new()
var _settings := SettingsLayer.new()
var _vital := ShaderMaterial.new()
var _last_health := -1
var _flash_tween: Tween
var _dial: Control
var _target := -1
var _position := 0.0
var _step_tween: Tween
var _pulse := ColorRect.new()
var _pulse_material := ShaderMaterial.new()


const OUTCOME := preload("res://scripts/experiments/slovozhor_diorama/outcome.png")
var _summary := ColorRect.new()
var _card := Panel.new()
var _heading: Label
var _scores: Array[Label] = []
var _again: Button
var _leave: Button
var _arrival_title: Label
var _arrival_hint: Label
var _shifting := false
var _reveal_tween: Tween


const SHAKE_TIME := .38
const FADE_IN := .12
const READ_TIME := 2.0
const FADE_OUT := .14
const REVEAL_TIME := SHAKE_TIME + FADE_IN + READ_TIME + FADE_OUT
var _spelling := SpellingFrame.new()


class SpellingFrame extends Control:
	const TRACKING := 2.0
	const PADDING := 68.0
	var word := ""
	var accents: Array[int] = []
	var point_size := 56
	var advances := PackedFloat32Array()

	func prepare(task: Dictionary, errors: Array[int]) -> void:
		hide()
		word = task["fullWord"]
		accents.clear()
		# A mask may have an extra slot whose correct answer is to omit a letter.
		var blank := 0
		var offset := 0
		for i in task["word"].length():
			if task["word"][i] == "_":
				var omit: bool = task["answers"][blank] == "_"
				blank += 1
				if omit:
					continue
				if errors.has(i):
					accents.append(offset)
			offset += 1
		var font := ThemeDB.fallback_font
		var bounds := (get_parent() as Control).size
		var limit := bounds.x - 2.0 * (PADDING + 34.0)
		point_size = 56
		var width := 0.0
		while true:
			advances.clear()
			width = -TRACKING
			for glyph: String in word:
				var step := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x + TRACKING
				advances.append(step)
				width += step
			if width <= limit or point_size <= 16:
				break
			point_size = maxi(16, floori(point_size * limit / width))
		size = Vector2(width + 2.0 * PADDING, 102)
		position = ((bounds - size) * .5).round()
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var frame := PackedVector2Array([Vector2(12, 0), Vector2(w - 12, 0), Vector2(w, 12),
				Vector2(w, h - 12), Vector2(w - 12, h), Vector2(12, h), Vector2(0, h - 12), Vector2(0, 12)])
		draw_colored_polygon(frame, Color("#081327c4"))
		frame.append(frame[0])
		draw_polyline(frame, Color("#f3cb85d9"), 1.6, true)
		for edge: float in [0.0, w]:
			var sign_x := 1.0 if edge == 0 else -1.0
			var center := Vector2(edge + 26 * sign_x, h * .5)
			draw_line(center, center + Vector2(25 * sign_x, 0), Color("#e5be7ebd"), 1.4, true)
			draw_colored_polygon(PackedVector2Array([center + Vector2.UP * 5, center + Vector2.RIGHT * 5,
					center + Vector2.DOWN * 5, center + Vector2.LEFT * 5]), Color("#ffda93"))
		var font := ThemeDB.fallback_font
		var base := roundf((h + font.get_ascent(point_size) - font.get_descent(point_size)) * .5)
		var cursor := Vector2(PADDING, base)
		for i in word.length():
			var marked := accents.has(i)
			var color := Color("#ffd05c") if marked else Color("#fff9e9")
			if marked:
				draw_string_outline(font, cursor, word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, 10, Color("#ffac302c"))
			draw_string_outline(font, cursor, word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, 4, Color("#060914"))
			draw_string(font, cursor, word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, point_size, color)
			cursor.x += advances[i]


func _build_feedback() -> void:
	_wave.hide()
	_time.text = ""
	_wave_caption.text = ""
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.add_theme_color_override("font_outline_color", Color("#090715"))
	_arrival_title = _label("", 32, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_arrival_hint = _label("", 19, PALE, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_arrival_title, Rect2(237, 34, 550, 44))
	_place(_arrival_hint, Rect2(237, 81, 550, 34))
	for caption: Label in [_arrival_title, _arrival_hint]:
		caption.add_theme_constant_override("outline_size", 6)
		caption.add_theme_color_override("font_outline_color", Color("#100919"))
		caption.hide()

	_summary.name = "BattleResult"
	_summary.color = Color("#0408139c")
	_summary.hide()
	_place(_summary, Rect2(0, 0, 1024, 576))
	_card.size = Vector2(520, 332)
	_card.position = Vector2(252, 122)
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_summary.add_child(_card)
	_heading = _label("", 31, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_attach(_heading, Rect2(25, 90, 470, 43))
	for i in 3:
		var x := 36 + 150 * i
		var number := _label("", 26, Color("#fff1cf"), HORIZONTAL_ALIGNMENT_CENTER)
		_attach(number, Rect2(x, 146, 148, 36))
		_scores.append(number)
		var caption := _label(["Слова", "Ошибки", "Удары по герою"][i], 16, Color("#d6dbed"), HORIZONTAL_ALIGNMENT_CENTER)
		_attach(caption, Rect2(x, 184, 148, 30))
	_again = _summary_button("Сыграть ещё раз", true)
	_attach(_again, Rect2(45, 240, 250, 56))
	_again.pressed.connect(restarted.emit)
	_leave = _summary_button("В меню", false)
	_attach(_leave, Rect2(307, 240, 168, 56))
	_leave.pressed.connect(lab_requested.emit)


func _attach(item: Control, rect: Rect2) -> void:
	item.position = rect.position
	item.size = rect.size
	_card.add_child(item)


func _summary_button(title: String, primary: bool) -> Button:
	var button := _button(title, 20)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var colors := ["#eac17d", "#ffe4a8", "#ce995d"] if primary else ["#172640", "#30436a", "#0f1729"]
	for i in 3:
		var style := _plate(Color(colors[i]), Color("#ffde99") if primary else Color("#bc935d"), 4)
		style.corner_detail = 1
		style.set_corner_radius_all(7)
		button.add_theme_stylebox_override(["normal", "hover", "pressed"][i], style)
	if primary:
		for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(state, Color("#201728"))
	return button


func show_result(title: String, count: int, total: int, wrong: int, hits: int) -> void:
	show_settle()
	_word_tiles.clear_word()
	_word_panel.hide()
	_hide_arrival()
	_gear.hide()
	var lost := title == "Поражение"
	var frame := StyleBoxTexture.new()
	frame.texture = OUTCOME
	frame.region_rect = Rect2(0, 996 if lost else 0, 1560, 996)
	_card.add_theme_stylebox_override("panel", frame)
	_heading.text = title
	_heading.add_theme_color_override("font_color", Color("#ffac9a") if lost else Color("#ffe4a7"))
	_scores[0].text = "%d / %d" % [count, total]
	_scores[1].text = str(wrong)
	_scores[2].text = str(hits)
	_summary.show()
	_summary.modulate.a = 0.0
	_card.position.y = 136
	_reveal_tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_reveal_tween.tween_property(_summary, "modulate:a", 1.0, .22)
	_reveal_tween.tween_property(_card, "position:y", 122.0, .26)


func show_for_intro() -> void:
	super.show_for_intro()
	if _reveal_tween and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_summary.hide()
	_gear.show()
	_hide_arrival()
	_pulse.hide()


func show_settle() -> void:
	super.show_settle()
	_spelling.hide()


func show_defense() -> void:
	_spelling.hide()
	_word_panel.hide()
	_correction.hide()
	_dpad.show()
	_set_hint("")


func set_wave_time(_seconds: float) -> void:
	pass


func show_attack_hint(hint: String) -> void:
	_attack_hint = hint
	if _hint.text == _normal_hint:
		_hint.text = hint
		_hint.show()


func clear_attack_hint() -> void:
	if _hint.visible and _hint.text == _attack_hint:
		_set_hint(_normal_hint)
	_attack_hint = ""


func show_interlude(title: String, hint: String) -> void:
	show_settle()
	_word_panel.hide()
	_word_tiles.clear_word()
	_shifting = not hint.is_empty()
	_progress.hide()
	_arrival_title.text = title
	_arrival_title.modulate.a = 0.0 if _shifting else 1.0
	_arrival_title.position.y = 34.0
	_arrival_title.add_theme_color_override("font_color", GOLD)
	_arrival_title.show()
	_arrival_hint.text = hint
	_arrival_hint.modulate.a = 0.0
	_arrival_hint.visible = _shifting


func _hide_arrival() -> void:
	_shifting = false
	_arrival_title.hide()
	_arrival_hint.hide()
	_progress.show()


func _sync_title(t: float) -> void:
	# The same normalized time drives the core ignition and the expanding rim.
	var light := smoothstep(.0, .15, t) * (1.0 - smoothstep(.20, .62, t))
	_arrival_title.modulate.a = smoothstep(.0, .15, t) * (1.0 - smoothstep(.84, 1.0, t))
	_arrival_title.position.y = 34.0 + 5.0 * (1.0 - smoothstep(.0, .26, t))
	_arrival_title.add_theme_color_override("font_color", GOLD.lerp(Color("#fff8de"), light))
	_arrival_hint.modulate.a = smoothstep(.05, .23, t) * (1.0 - smoothstep(.84, 1.0, t))


func show_answer(task: Dictionary, success: bool) -> void:
	show_settle()
	if success:
		_word_tiles.restore_word(task)
		_word_tiles.highlights.clear()
		(_word_tiles as EnamelRow).sweep = 0.0


func mark_errors(task: Dictionary, entered: Array[String]) -> void:
	var row := _word_tiles as EnamelRow
	row.show_question(task["word"], entered)
	row.highlights.clear()
	var blank := 0
	for i in task["word"].length():
		if task["word"][i] == "_":
			if entered[blank] != task["answers"][blank]:
				row.errors.append(i)
			blank += 1
	_spelling.prepare(task, row.errors)


func advance_feedback(task: Dictionary, elapsed: float, success: bool) -> void:
	var row := _word_tiles as EnamelRow
	if success:
		if row.sweep < 0:
			return
		row.sweep = elapsed / .82 if elapsed < .82 else -1.0
		row.queue_redraw()
		return
	if not row.errors.is_empty():
		row.shake = clampf(elapsed / SHAKE_TIME, 0, 1)
		row.queue_redraw()
		if elapsed < SHAKE_TIME:
			return
		row.restore_word(task, .87)
	_spelling.visible = elapsed >= SHAKE_TIME and elapsed < REVEAL_TIME
	_spelling.modulate.a = smoothstep(SHAKE_TIME, SHAKE_TIME + FADE_IN, elapsed) * (1.0 -
			smoothstep(REVEAL_TIME - FADE_OUT, REVEAL_TIME, elapsed))


func build() -> void:
	super.build()
	_enemy_hp.hide()
	_enemy_meter.hide()
	for control in get_children():
		if control is ColorRect:
			control.hide()
		if control is Button and control.pressed.is_connected(lab_requested.emit):
			control.hide()
			control.queue_free()
	_spelling.name = "CorrectSpelling"
	_spelling.mouse_filter = MOUSE_FILTER_IGNORE
	_spelling.hide()
	add_child(_spelling)
	_build_settings()
	_meter.hide()
	var bar := TextureRect.new()
	bar.name = "KnightHealth"
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.texture = preload("res://scripts/experiments/slovozhor_diorama/knight_health.png")
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	_vital.shader = preload("res://scripts/experiments/slovozhor_diorama/knight_vitality.gdshader")
	bar.material = _vital
	_place(bar, Rect2(8, 0, 280, 76))
	move_child(bar, _hp.get_index())
	_hp.position = Vector2(60, 22)
	_hp.size = Vector2(209, 32)
	_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp.add_theme_font_size_override("font_size", 18)
	_phase.position = Vector2(395, 3)
	_phase.size = Vector2(234, 31)
	_progress.position = Vector2(395, 34)
	_progress.size = Vector2(234, 25)
	for label: Label in [_hp, _phase, _progress]:
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_color_override("font_outline_color", Color("#100910"))
	_letters.position = Vector2(323, 475)
	_letters.size = Vector2(378, 84)
	_letters.add_theme_constant_override("separation", 14)
	_correction.position = Vector2(292, 491)
	_correction.size = Vector2(440, 51)
	_dial = Control.new()
	_dial.name = "MagicClock"
	_dial.mouse_filter = MOUSE_FILTER_IGNORE
	_dial.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_dial.draw.connect(_draw_dial)
	_place(_dial, Rect2(844, 1, DIAL_SIZE, DIAL_SIZE))
	move_child(_dial, _comic.get_index())
	_pulse_material.shader = preload("res://scripts/experiments/slovozhor_diorama/clock_pulse.gdshader")
	_pulse.material = _pulse_material
	_pulse.mouse_filter = MOUSE_FILTER_IGNORE
	_pulse.size = _dial.size
	_pulse.hide()
	_dial.add_child(_pulse)
	_build_feedback()


func _set_flash(amount: float) -> void:
	_vital.set_shader_parameter("hit", amount)


func _refresh_life(health: int, maximum: int) -> void:
	_hp.text = "%d / %d" % [health, maximum]
	_vital.set_shader_parameter("fill_ratio", clampf(float(health) / maxi(1, maximum), 0.0, 1.0))
	if health == _last_health:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	if health < _last_health:
		_set_flash(1.0)
		_flash_tween = create_tween()
		_flash_tween.tween_method(_set_flash, 1.0, 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_set_flash(0.0)
	_last_health = health


func set_shift_progress(progress: float) -> void:
	if _shifting:
		_sync_title(progress)
	_pulse.visible = progress > 0.0 and progress < 1.0
	if _pulse.visible:
		_pulse_material.set_shader_parameter("progress", progress)


class SettingsLayer extends Button:
	func _input(event: InputEvent) -> void:
		if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			pressed.emit()


func _build_settings() -> void:
	_gear.name = "Settings"
	_gear.accessibility_name = "Настройки"
	_gear.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_gear.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var frames := {"normal": 0, "hover": 1, "pressed": 2, "hover_pressed": 2}
	for state: String in frames:
		var face := StyleBoxTexture.new()
		face.texture = SETTINGS_ART
		face.region_rect = Rect2(frames[state] * 272, 0, 272, 272)
		face.set_content_margin_all(0)
		_gear.add_theme_stylebox_override(state, face)
	_gear.pressed.connect(_open_settings)
	_place(_gear, Rect2(759, 1, 68, 68))
	move_child(_gear, _comic.get_index())

	_settings.name = "SettingsLayer"
	_settings.accessibility_name = "Продолжить бой"
	_settings.focus_mode = FOCUS_NONE
	_settings.process_mode = PROCESS_MODE_ALWAYS
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("#050a1959")
	for state: String in frames:
		_settings.add_theme_stylebox_override(state, shade)
	_settings.pressed.connect(_close_settings)
	_settings.hide()
	_place(_settings, Rect2(0, 0, 1024, 576))
	var panel := Panel.new()
	panel.position = Vector2(594, 68)
	panel.size = Vector2(240, 148)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var face := StyleBoxTexture.new()
	face.texture = SETTINGS_ART
	face.region_rect = Rect2(0, 272, 960, 592)
	panel.add_theme_stylebox_override("panel", face)
	_settings.add_child(panel)
	for i in 2:
		var item := _button(["Камера", "В лабораторию"][i], 20)
		item.name = ["Camera", "Lab"][i]
		item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.position = Vector2(8, 15 + i * 64)
		item.size = Vector2(224, 60)
		for state: String in frames:
			var bg := StyleBoxFlat.new()
			bg.bg_color = [Color.TRANSPARENT, Color("#7299dc33"), Color("#ffbf5833")][frames[state]]
			bg.content_margin_left = 57
			bg.set_corner_radius_all(4)
			item.add_theme_stylebox_override(state, bg)
		item.pressed.connect(_choose_setting.bind(i))
		panel.add_child(item)


func _open_settings() -> void:
	_touches.clear()
	if _stick:
		_stick.reset()
	_settings.show()
	settings_changed.emit(true)


func _close_settings() -> void:
	if _settings.visible:
		_settings.hide()
		settings_changed.emit(false)


func _choose_setting(index: int) -> void:
	_close_settings()
	if index == 0:
		camera_requested.emit()
	else:
		lab_requested.emit()


# Use the common layout and slot coordinates for the boss's extraction and pickup effects.
class EnamelRow extends "res://scripts/battle_lab/lab_word_tiles.gd":
	const ART := preload("res://scripts/experiments/slovozhor_diorama/letter_enamel.png")
	var sequential := false
	var sweep := -1.0
	var shake := 0.0
	var errors: Array[int] = []

	func set_slots(values: Array[String], added := -1, seconds := .64) -> void:
		sweep = -1.0
		shake = 0.0
		errors.clear()
		super.set_slots(values, added, seconds)

	func _gleam(box: Rect2, intensity: float) -> void:
		var tint := Color("#ffe693")
		tint.a = .77 * intensity
		var top := Vector2(box.get_center().x, box.position.y + 2.0)
		var end := Vector2(box.size.x * .34, 0)
		draw_line(top - end, top + end, tint, 2.0, true)
		var star := top + end * .54
		draw_line(star - Vector2.UP * 5, star + Vector2.UP * 5, tint, 1.4, true)
		draw_circle(star, 2.1, tint, true, -1.0, true)


	func _draw() -> void:
		if glyphs.is_empty():
			return
		var face := ThemeDB.fallback_font
		var tile := Vector2(_spacing() - 2, 50)
		var font_size := mini(29, floori(tile.x * .78))
		var active := glyphs.find("") if sequential else -1
		var base := roundf((face.get_ascent(font_size) - face.get_descent(font_size)) * .5)
		for index: int in glyphs.size():
			var center := slot_point(index)
			var wrong := errors.has(index)
			if wrong:
				center.x += 3.2 * sin(shake * TAU * 2.0) * (1.0 - shake)
			var box := Rect2(center - tile * .5, tile)
			var glyph := glyphs[index]
			var missing := glyph.is_empty()
			var frame := 2 if index == active else (1 if missing else 0)
			draw_texture_rect_region(ART, box, Rect2(frame * 176, 0, 176, 200))
			var time := float(highlights.get(index, 0.0))
			var glow := 0.0 if is_inf(time) else smoothstep(0.0, .24, time)
			var shine := 0.0
			if sweep >= 0.0:
				var distance := float(index) / maxi(1, glyphs.size() - 1) - lerpf(-.30, 1.30, sweep)
				shine = 1.0 - smoothstep(.0, .30, absf(distance))
				glow = shine
			if glow > 0.0:
				draw_texture_rect_region(ART, box, Rect2(528, 0, 176, 200), Color(1, 1, 1, glow))
			if shine > 0.0:
				_gleam(box, shine)
			if wrong:
				draw_rect(box.grow(-2.0), Color("#a31126db"))
				draw_rect(box.grow(-2.0), Color("#ff7370"), false, 2.2)
			if missing or glyph == "_":
				var start := center + Vector2(0, 10)
				var stroke := Vector2(roundf(tile.x * .23), 0)
				var color := Color("#fff1ac") if index == active else Color("#edc383")
				if not missing:
					color = Color("#c0e0ff")
				if wrong:
					color = Color("#fff1ec")
				draw_line(start - stroke, start + stroke, color, 3.0, true)
				continue
			var width := face.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var point := (center + Vector2(-width * .5, base)).round()
			var ink := Color("#fff5db").lerp(Color("#ffe690"), glow)
			if wrong:
				ink = Color("#fff1ec")
			elif is_inf(time):
				ink = Color("#b2dbff")
			draw_string_outline(face, point, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color("#090918"))
			draw_string(face, point, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func _build_word_row() -> void:
	super._build_word_row()
	var row := EnamelRow.new()
	row.position = _word_tiles.position
	row.size = _word_tiles.size
	row.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_word_tiles.replace_by(row)
	_word_tiles.free()
	_word_tiles = row


func update_word(task: Dictionary, entered: Array[String]) -> void:
	(_word_tiles as EnamelRow).sequential = true
	super.update_word(task, entered)


func present_template(values: Array[String], hint: String) -> void:
	_hide_arrival()
	(_word_tiles as EnamelRow).sequential = false
	super.present_template(values, hint)


func _key_surface(frame: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = EnamelRow.ART
	style.region_rect = Rect2(frame * 336, 200, 336, 336)
	style.set_content_margin_all(0)
	return style


func _show_choices(options: Array) -> void:
	super._show_choices(options)
	var width := minf(84, floorf((_letters.size.x - (options.size() - 1) * 14) / options.size()))
	var normal := _key_surface(0)
	var hover := _key_surface(1)
	var down := _key_surface(2)
	for key: Button in _letters.get_children():
		key.custom_minimum_size = Vector2(width, 84)
		key.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		key.add_theme_font_size_override("font_size", 37)
		key.add_theme_constant_override("outline_size", 4)
		key.add_theme_color_override("font_outline_color", Color("#090817"))
		key.add_theme_color_override("font_color", Color("#fff3d4"))
		key.add_theme_color_override("font_pressed_color", Color("#fff5b5"))
		key.add_theme_stylebox_override("normal", normal)
		key.add_theme_stylebox_override("hover", hover)
		key.add_theme_stylebox_override("pressed", down)
		key.add_theme_stylebox_override("hover_pressed", down)


func refresh_boss(health: int, maximum: int, boss_hp: int, boss_maximum: int, phase: int,
		progress: int, goal: int, phase_name: String) -> void:
	super.refresh_boss(health, maximum, boss_hp, boss_maximum, phase, progress, goal, phase_name)
	_refresh_life(health, maximum)
	_phase.text = "Словожор"
	_progress.text = "Фаза %s  ·  %s" % [STAGES[phase], phase_name]
	if _shifting:
		_arrival_title.text = _progress.text
	# Advancing the phase and resetting its local counter represent the same
	# mark as the previous phase's last word. Damage events can refresh it too.
	var mark := phase * SECTOR + roundi(float(progress * SECTOR) / maxi(goal, 1))
	if mark == _target:
		return
	if _step_tween and _step_tween.is_valid():
		_step_tween.kill()
	var animate := _target >= 0 and mark == _target + 1
	_target = mark
	if animate:
		_step_tween = _dial.create_tween()
		_step_tween.tween_method(_set_dial, _position, float(mark), .57).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_set_dial(mark)


func _set_dial(value: float) -> void:
	_position = value
	_dial.queue_redraw()


func _layer(index: int, alpha := 1.0) -> void:
	var cell := MagicDial.get_width() / 4.0
	var source := Rect2((index % 4) * cell, floorf(index / 4.0) * cell, cell, cell)
	var dest := Rect2(-_dial.size * .5, _dial.size)
	_dial.draw_texture_rect_region(MagicDial, dest, source, Color(1, 1, 1, alpha))


func _draw_dial() -> void:
	var base := floori(_position)
	var fraction := _position - base
	var center := _dial.size * .5
	var angle := -TAU * _position / MARKS
	_dial.draw_set_transform(center)
	_layer(base)
	if fraction > 0.0:
		_layer(base + 1, fraction)
	if base == MARKS:
		return
	var intact := 1.0 - smoothstep(MARKS - .38, MARKS, _position)
	_dial.draw_set_transform(center, angle)
	_layer(13, intact)
	_dial.draw_set_transform(center)
	_layer(15, intact)
	_layer(14, intact * (1.0 - .72 * _position / MARKS))
	if fraction > 0.0:
		var origin := Vector2.UP.rotated(-TAU * (base + .5) / MARKS) * DIAL_SIZE * .31
		var strength := sin(fraction * PI)
		for i in 16:
			var drift := Vector2.UP.rotated(i * 2.4) * (9 + i % 5 * 4) * fraction
			var tint := Color("#ffd995") if i % 3 == 0 else Color("#ff4350")
			tint.a = strength
			_dial.draw_circle(origin + drift, 1.6 - fraction, tint)
