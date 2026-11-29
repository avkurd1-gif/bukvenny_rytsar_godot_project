extends Control

# Скрипт добавляет рабочие кнопки этапов поверх карты.
# Координаты берутся из существующих Marker2D в StageAnchors,
# поэтому не требуется вручную создавать кнопки в сцене.

const BATTLE_SCENE_PATH: String = "res://scenes/battle/Battle.tscn"
const MAP_TEXTURE_PATH := "res://assets/backgrounds/world_map_master.png"

@onready var map_layers: Control = $MapLayers


func _ready() -> void:
	if $Background.texture == null and ResourceLoader.exists(MAP_TEXTURE_PATH):
		$Background.texture = load(MAP_TEXTURE_PATH)
	$FallbackBackground.visible = $Background.texture == null
	if $FallbackBackground.visible:
		$MapLayers/PathLayer.draw.connect(_draw_fallback_path)
	_create_stage_buttons()


func _draw_fallback_path() -> void:
	var anchors := $MapLayers/StageAnchors
	var layout := PackedVector2Array([
		anchors.get_node("Stage1").position, anchors.get_node("Stage2").position,
		anchors.get_node("Stage3").position, anchors.get_node("Stage4Boss").position
	])
	$MapLayers/PathLayer.draw_polyline(layout, Color("#53606c"), 3.0, true)


func _create_stage_buttons() -> void:
	# Удаляем только кнопки, созданные этим скриптом,
	# чтобы при повторном открытии сцены не было дублей.
	for child: Node in map_layers.get_children():
		if str(child.name).begins_with("RuntimeStageButton_"):
			map_layers.remove_child(child)
			child.queue_free()

	var anchors: Node = get_node_or_null("MapLayers/StageAnchors")
	if anchors == null:
		push_error("На карте не найден MapLayers/StageAnchors.")
		return

	var unlocked_stage: int = int(GameState.get("current_stage"))

	for stage_id: int in range(1, 5):
		var marker_name: String = "Stage4Boss" if stage_id == 4 else "Stage%d" % stage_id
		var marker: Node2D = anchors.get_node_or_null(marker_name) as Node2D
		if marker == null:
			push_warning("Не найден маркер карты: " + marker_name)
			continue

		var stage_button: Button = Button.new()
		stage_button.name = "RuntimeStageButton_%d" % stage_id
		var button_width := 148.0 if stage_id == 1 else 112.0
		stage_button.custom_minimum_size = Vector2(button_width, 68)
		stage_button.size = stage_button.custom_minimum_size
		stage_button.position = marker.position - stage_button.size * 0.5
		stage_button.text = "ЭТАП %d" % stage_id
		if stage_id == 1:
			stage_button.text = "ТИХИЙ БРОД"
		elif stage_id == 4:
			stage_button.text = "БОСС"
		stage_button.disabled = stage_id > unlocked_stage
		stage_button.add_theme_font_size_override("font_size", 19 if stage_id < 4 else 17)
		_stage_button_style(stage_button, stage_button.disabled, stage_id == 4)
		stage_button.pressed.connect(_on_stage_pressed.bind(stage_id))
		map_layers.add_child(stage_button)


func _stage_button_style(button: Button, locked: bool, is_boss: bool) -> void:
	var normal_style: StyleBoxFlat = StyleBoxFlat.new()
	var hover_style: StyleBoxFlat = StyleBoxFlat.new()
	var pressed_style: StyleBoxFlat = StyleBoxFlat.new()
	var disabled_style: StyleBoxFlat = StyleBoxFlat.new()

	if locked:
		normal_style.bg_color = Color(0.10, 0.08, 0.13, 0.93)
		normal_style.border_color = Color(0.30, 0.27, 0.34, 1.0)
		button.add_theme_color_override("font_color", Color(0.57, 0.54, 0.60))
	else:
		normal_style.bg_color = Color(0.16, 0.07, 0.25, 0.96) if is_boss else Color(0.08, 0.12, 0.19, 0.96)
		normal_style.border_color = Color(0.75, 0.48, 0.95, 1.0) if is_boss else Color(0.95, 0.73, 0.32, 1.0)
		button.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))

	hover_style.bg_color = normal_style.bg_color.lightened(0.16)
	hover_style.border_color = normal_style.border_color.lightened(0.10)
	pressed_style.bg_color = normal_style.bg_color.darkened(0.15)
	pressed_style.border_color = normal_style.border_color
	disabled_style.bg_color = Color(0.08, 0.07, 0.10, 0.88)
	disabled_style.border_color = Color(0.25, 0.23, 0.28, 1.0)

	for style: StyleBoxFlat in [normal_style, hover_style, pressed_style, disabled_style]:
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.corner_radius_top_left = 10
		style.corner_radius_top_right = 10
		style.corner_radius_bottom_left = 10
		style.corner_radius_bottom_right = 10

	button.add_theme_stylebox_override("normal", normal_style)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("disabled", disabled_style)


func _on_stage_pressed(stage_id: int) -> void:
	if not GameState.is_stage_unlocked(stage_id):
		return

	if stage_id == 1:
		if GameState.get_brod_checkpoint() == GameState.BrodCheckpoint.COMPLETE:
			GameState.start_brod_replay()
		GameState.open_tikhiy_brod()
		return

	GameState.select_stage(stage_id)
	get_tree().change_scene_to_file(BATTLE_SCENE_PATH)
