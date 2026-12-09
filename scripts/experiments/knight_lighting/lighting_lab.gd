extends Control

signal back_requested

const Lake := preload("res://scenes/experiments/KlyaksaLake.tscn")
const Frames := preload("res://scripts/experiments/diorama/knight_frames.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
const Relief := preload("res://scripts/experiments/knight_lighting/stand_relief.gd")
const FINISH := preload("res://scripts/experiments/knight_lighting/stand_finish.gdshader")
const BATTLE_CONFIG := "res://data/battle_lab/inkling_duel.json"
const VIEW := Vector2i(1024, 576)
const MODES := ["A · Игровой", "B · Мягкий свет", "C · Полированный металл", "D · Роспись фигурки"]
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

var _base_material: ShaderMaterial
var _finish_material := ShaderMaterial.new()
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
	lake.enable_miniature(Frames.ATLAS)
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
	var feet: Vector3 = lake.to_water(Vector2(float(spawn[0]), float(spawn[1])) * bounds.size, bounds)
	Frames.place(lake.knight, lake.camera, feet)
	lake.knight.modulate = Color("#dce8ff")
	lake._miniature.sync_actors(lake.knight, lake.camera, feet, 0.0)

	_base_material = lake.knight.material_override
	var atlas := lake.knight.texture as AtlasTexture
	var atlas_size := atlas.atlas.get_size()
	var normalized := Rect2(atlas.region.position / atlas_size, atlas.region.size / atlas_size)
	var image := atlas.atlas.get_image()
	if image.is_compressed():
		image.decompress()
	_finish_material.shader = FINISH
	_finish_material.set_shader_parameter("frames", atlas.atlas)
	_finish_material.set_shader_parameter("frame_rect", Vector4(normalized.position.x, normalized.position.y,
		normalized.size.x, normalized.size.y))
	_finish_material.set_shader_parameter("texel", Vector2.ONE / atlas_size)
	_finish_material.set_shader_parameter("relief_map", Relief.from_frame(image.get_region(Rect2i(atlas.region))))

	var sprite_half: Vector2 = Frames.CELL * lake.knight.pixel_size * .5
	var upper: Vector2 = lake.camera.unproject_position(
		lake.knight.to_global(Vector3(-sprite_half.x, sprite_half.y, 0.0)))
	var lower: Vector2 = lake.camera.unproject_position(
		lake.knight.to_global(Vector3(sprite_half.x, -sprite_half.y, 0.0)))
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
	var title := _label(header, "Свет на рыцаре", 24)
	title.add_theme_color_override("font_color", Color("#ffd487"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header, "В Battle Lab", back_requested.emit)
	var switcher := HFlowContainer.new()
	stack.add_child(switcher)
	var group := ButtonGroup.new()
	for index: int in MODES.size():
		var button := _button(switcher, MODES[index], select_mode.bind(index))
		button.toggle_mode = true
		button.button_group = group
		_buttons.append(button)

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
	var caption := _label(title, String(entry[1]), 14)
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
	_mode_name.text = "A показывает текущий игровой свет. Регуляторы действуют в B–D." if index == 0 else "Регуляторы общие для B–D."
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
	button.pressed.connect(action)
	parent.add_child(button)
	return button
