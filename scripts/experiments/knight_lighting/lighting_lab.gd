extends Control

signal back_requested

const Lake := preload("res://scenes/experiments/KlyaksaLake.tscn")
const Duel := preload("res://scripts/battle_lab/inkling_duel.gd")
const Frames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const KnightMaterial := preload("res://scripts/experiments/knight_lighting/knight_material.gd")
const InkMaterial := preload("res://scripts/experiments/klyaksa_diorama/ink_material.gd")
const BATTLE_CONFIG := "res://data/battle_lab/inkling_duel.json"
const VIEW := Vector2i(1024, 576)
const MODES := ["A · Исходный", "B · Мягкий свет", "C · Полированный металл", "D · Роспись фигурки"]
const BOSS_MODES := ["A · Исходный", "B · Мягкий свет", "C · Влажный блеск", "D · Объёмные чернила"]
const BOSS_CLIPS: Array[String] = ["Стойка", "Замах", "Удар", "Возврат", "Попадание", "Погружение", "Цикл атаки"]
enum Clip { STILL, IDLE, WALK, ATTACK }
enum InkClip { STILL, WINDUP, SWING, RECOVERY, HIT, SINK, ATTACK }
const CONTROLS := [
	[&"azimuth", "Свет слева / справа", -85.0, 85.0, -42.0, "°"],
	[&"elevation", "Высота света", 5.0, 80.0, 39.0, "°"],
	[&"metal_highlights", "Блики металла", 0.0, 180.0, 100.0, "%"],
	[&"volume", "Выраженность объёма", 0.0, 165.0, 100.0, "%"],
	[&"roughness", "Шероховатость", 12.0, 85.0, 37.0, "%"],
	[&"rim_light", "Контурный свет", 0.0, 175.0, 72.0, "%"],
]

var stage: SubViewport
var lake
var detail_region: Rect2i
var mode := 0
var inspect_boss := false

var _base_material: ShaderMaterial
var _finish_material: ShaderMaterial
var _atlas: AtlasTexture
var _feet: Vector3
var _animation: OptionButton
var _facing_picker: OptionButton
var _clip := Clip.STILL
var _ink_clip := InkClip.STILL
var _facing := 2
var _animation_time := 0.0
var _playing := true
var _sliders: Dictionary[StringName, HSlider] = {}
var _buttons: Array[Button] = []
var _views: BoxContainer
var _controls: GridContainer
var _mode_name: Label


func _ready() -> void:
	_build_stage()
	_build_ui()
	resized.connect(_reflow)
	_reflow()
	select_mode(0)
	set_process(false)
	if DisplayServer.get_name() != "headless":
		_settle_stage()


func _build_stage() -> void:
	stage = SubViewport.new()
	stage.size = VIEW
	stage.own_world_3d = true
	stage.gui_disable_input = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)

	lake = Lake.instantiate()
	stage.add_child(lake)
	lake.enable_miniature(Frames.ATLAS, false)
	var battle: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BATTLE_CONFIG))
	var data: Dictionary = battle["arena"]
	var bounds := Rect2(0, 0, float(data["width"]), float(data["height"]))
	var settings := Profile.defaults().merged(Profile.LAKE_CAMERA, true).merged(Profile.LAKE_IMAGE, true)
	lake.apply_view_settings(settings, bounds, float(battle["hero"]["hit_radius"]))
	lake.water.set_shader_parameter("fixed_time", 1.35)
	lake.focus.set_shader_parameter("fixed_time", 1.35)
	var normals: NoiseTexture2D = lake.water.get_shader_parameter("wave_normals")
	normals.changed.connect(_redraw_stage)
	var spawn: Array = data["spawn"]
	_feet = lake.to_water(Vector2(float(spawn[0]), float(spawn[1])) * bounds.size, bounds)
	Frames.place(lake.knight, lake.camera, _feet)
	lake.knight.modulate = Color("#dce8ff")
	lake._miniature.sync_actors(lake.knight, lake.camera, _feet, 0.0)

	var sprite: Sprite3D = lake.klyaksa if inspect_boss else lake.knight
	if inspect_boss:
		_finish_material = InkMaterial.make()
		lake.actor.animated_attack = true
	else:
		_base_material = sprite.material_override
		_atlas = sprite.texture
		_finish_material = KnightMaterial.make(_atlas, KnightMaterial.LAKE_RELIEF)
	var half_size := sprite.texture.get_size() * sprite.pixel_size * .5
	var camera: Camera3D = lake.camera
	var up := Vector3.UP if inspect_boss else camera.global_basis.y
	var right := camera.global_basis.x
	var extent := up * half_size.y - right * half_size.x
	var upper := camera.unproject_position(sprite.global_position + extent)
	var lower := camera.unproject_position(sprite.global_position - extent)
	detail_region = Rect2i(Rect2(upper, lower - upper).grow(6.0)).intersection(Rect2i(Vector2i.ZERO, VIEW))


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("#101321")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 14)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 9)
	margin.add_child(stack)

	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := _label(header, "Свет на Кляксе" if inspect_boss else "Свет на рыцаре", 24)
	title.add_theme_color_override("font_color", Color("#ffd487"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header, "В Battle Lab", back_requested.emit)
	var switcher := HFlowContainer.new()
	stack.add_child(switcher)
	var group := ButtonGroup.new()
	var modes := BOSS_MODES if inspect_boss else MODES
	for index: int in modes.size():
		var button := _button(switcher, modes[index], select_mode.bind(index))
		button.toggle_mode = true
		button.button_group = group
		_buttons.append(button)

	var animation_row := HFlowContainer.new()
	stack.add_child(animation_row)
	if inspect_boss:
		_animation = _options(animation_row, BOSS_CLIPS, InkClip.STILL)
		_animation.item_selected.connect(_select_ink_clip)
	else:
		_animation = _options(animation_row, ["Один кадр", "Стойка", "Ходьба", "Атака"], Clip.STILL)
		_animation.item_selected.connect(_select_clip)
		_facing_picker = _options(animation_row, ["Спереди", "Левый бок", "Со спины", "Правый бок"], 2)
		_facing_picker.item_selected.connect(func(index: int) -> void:
			_facing = index
			_animation_time = 0.0
			_apply_pose())
	var pause := _button(animation_row, "Пауза", Callable())
	pause.toggle_mode = true
	pause.toggled.connect(func(stopped: bool) -> void:
		_playing = not stopped
		pause.text = "Продолжить" if stopped else "Пауза"
		_update_playback())

	_views = BoxContainer.new()
	_views.add_theme_constant_override("separation", 12)
	stack.add_child(_views)
	var preview := _add_view(_views, "Игровой кадр", stage.get_texture(), Vector2(0, 212))
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var detail := AtlasTexture.new()
	detail.atlas = stage.get_texture()
	detail.region = Rect2(detail_region)
	detail.filter_clip = true
	_add_view(_views, "Крупный план", detail, Vector2(210, 212))
	_mode_name = _label(stack, "", 14)
	_controls = GridContainer.new()
	_controls.add_theme_constant_override("h_separation", 18)
	_controls.add_theme_constant_override("v_separation", 6)
	stack.add_child(_controls)
	for entry: Array in CONTROLS:
		_slider(entry)
	_button(stack, "Сбросить свет", _reset_lighting)


func _add_view(parent: Control, title: String, texture: Texture2D, extent: Vector2) -> VBoxContainer:
	var column := VBoxContainer.new()
	parent.add_child(column)
	_label(column, title, 14)
	var display := TextureRect.new()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.texture = texture
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	display.custom_minimum_size = extent
	display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(display)
	return column


func _slider(entry: Array) -> void:
	var row := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls.add_child(row)
	var title := HBoxContainer.new()
	row.add_child(title)
	var caption_text := "Блеск чернил" if inspect_boss and entry[0] == &"metal_highlights" else String(entry[1])
	var caption := _label(title, caption_text, 14)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var unit: String = entry[5]
	var value: float = entry[4]
	var readout := _label(title, "%d%s" % [roundi(value), unit], 14)
	var slider := HSlider.new()
	slider.min_value = entry[2]
	slider.max_value = entry[3]
	slider.step = 1.0
	slider.value = value
	slider.custom_minimum_size.y = 25.0
	row.add_child(slider)
	_sliders[entry[0]] = slider
	slider.value_changed.connect(func(changed: float) -> void:
		readout.text = "%d%s" % [roundi(changed), unit]
		_apply_light())


func select_mode(index: int) -> void:
	mode = index
	_buttons[index].set_pressed_no_signal(true)
	for slider: HSlider in _sliders.values():
		slider.editable = index != 0
	_mode_name.text = "A показывает исходное освещение. Регуляторы действуют в B–D." if index == 0 else "Регуляторы общие для B–D."
	if inspect_boss:
		lake.actor.material = null if index == 0 else _finish_material
		lake.actor.queue_redraw()
	else:
		lake.knight.material_override = _base_material if index == 0 else _finish_material
	_apply_light()


func _apply_light() -> void:
	var bearing := deg_to_rad(_sliders[&"azimuth"].value)
	var height := deg_to_rad(_sliders[&"elevation"].value)
	var direction := Vector3(sin(bearing) * cos(height), sin(height), cos(bearing) * cos(height))
	_finish_material.set_shader_parameter("finish", mode)
	_finish_material.set_shader_parameter("key_direction", direction)
	for entry: StringName in [&"metal_highlights", &"volume", &"roughness", &"rim_light"]:
		_finish_material.set_shader_parameter(entry, _sliders[entry].value * .01)
	_redraw_stage()


func _reset_lighting() -> void:
	for entry: Array in CONTROLS:
		_sliders[entry[0]].value = entry[4]


func _options(parent: Control, labels: Array[String], selected: int) -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 38.0
	for label: String in labels:
		picker.add_item(label)
	parent.add_child(picker)
	picker.select(selected)
	return picker


func _select_clip(index: int) -> void:
	_clip = index as Clip
	_facing_picker.disabled = _clip == Clip.ATTACK
	_animation_time = 0.0
	_apply_pose()
	_update_playback()


func _select_ink_clip(index: int) -> void:
	_ink_clip = index as InkClip
	_animation_time = 0.0
	_apply_ink_pose()
	_update_playback()


func _update_playback() -> void:
	var animated := _ink_clip >= InkClip.HIT if inspect_boss else _clip != Clip.STILL
	set_process(_playing and animated)


func _process(delta: float) -> void:
	_animation_time += delta
	if inspect_boss:
		_apply_ink_pose()
	else:
		_apply_pose()


func _apply_ink_pose() -> void:
	var actor = lake.actor
	var art := InkMaterial.Art
	actor.clock = 1.35 + _animation_time
	actor.attack_age = INF
	actor.flare = 0.0
	actor.defeat = 0.0
	match _ink_clip:
		InkClip.WINDUP:
			actor.attack_age = -.23
		InkClip.SWING:
			actor.attack_age = art.SWING_TIME * .5
		InkClip.RECOVERY:
			actor.attack_age = (art.SWING_TIME + art.RECOVERY_TIME) * .5
		InkClip.HIT:
			actor.flare = 1.0 - clampf(fposmod(_animation_time, 1.10) / .55, 0.0, 1.0)
		InkClip.SINK:
			actor.defeat = minf(fposmod(_animation_time, 2.85) / 2.4, 1.0)
		InkClip.ATTACK:
			actor.attack_age = fposmod(_animation_time, 1.55) - .55
	actor.queue_redraw()
	_redraw_stage()


func _apply_pose() -> void:
	var attack := -1.0
	if _clip == Clip.ATTACK:
		attack = minf(fposmod(_animation_time, Duel.SHOT_TIME + .28) / Duel.SHOT_TIME, 1.0)
	var frame := Frames.region(_facing, _clip == Clip.WALK, _animation_time, attack)
	if _atlas.region == frame:
		return
	_atlas.region = frame
	KnightMaterial.set_frame(_finish_material, _atlas)
	lake._miniature.sync_actors(lake.knight, lake.camera, _feet, 0.0)
	_redraw_stage()


func _reflow() -> void:
	var wide := size.x >= 715.0
	_views.vertical = not wide
	_controls.columns = 3 if wide else 1


func _settle_stage() -> void:
	for frame: int in 3:
		await RenderingServer.frame_post_draw
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func _redraw_stage() -> void:
	if stage.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		back_requested.emit()
	elif event.physical_keycode in [KEY_A, KEY_B, KEY_C, KEY_D]:
		select_mode(event.physical_keycode - KEY_A)
	else:
		return
	get_viewport().set_input_as_handled()


func _label(parent: Control, caption: String, size_in_pixels: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size_in_pixels)
	parent.add_child(label)
	return label


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38.0
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button
