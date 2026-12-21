extends "res://scripts/battle_lab/inkling_hud.gd"

signal camera_requested

@export var brod_exit := false
@export var scene_title := "ЧЁРНОЕ ОЗЕРО"
@export var scene_title_font_size := 20
@export var boss_title := "Клякса"

var _boss_health: Label
var _boss_meter: ProgressBar


func build() -> void:
	super.build()
	var camera_button := _button("Камера", 16)
	_place(camera_button, Rect2(245, 10, 112, 43))
	camera_button.pressed.connect(camera_requested.emit)
	if brod_exit:
		_phase.position = Vector2(356, 11)
		_phase.size = Vector2(316, 41)
		_phase.add_theme_font_size_override("font_size", 18)
		return
	_phase.position = Vector2(254, 29)
	_phase.size = Vector2(438, 27)
	_phase.add_theme_font_size_override("font_size", 16)
	_phase.modulate = Color("#d3bd9e")
	_progress.position = Vector2(675, 38)
	_progress.size = Vector2(171, 21)
	_progress.add_theme_font_size_override("font_size", 14)
	_boss_health = _label(boss_title, 17, PALE, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_boss_health, Rect2(672, 6, 174, 23))
	_boss_meter = ProgressBar.new()
	_boss_meter.show_percentage = false
	_boss_meter.add_theme_stylebox_override("background", _plate(Color("#372943"), Color.TRANSPARENT))
	_boss_meter.add_theme_stylebox_override("fill", _plate(Color("#af63c4"), Color.TRANSPARENT))
	_place(_boss_meter, Rect2(698, 31, 148, 5))

	var title := _label(scene_title, scene_title_font_size, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_place(title, Rect2(270, 5, 408, 26))
	var border := Panel.new()
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color.TRANSPARENT
	frame.border_color = Color("#c398618e")
	frame.set_border_width_all(1)
	border.add_theme_stylebox_override("panel", frame)
	_place(border, Rect2(4, 3, 1016, 570))


func show_boss_health(health: int, maximum: int) -> void:
	_boss_health.text = "%s   %d / %d" % [boss_title, health, maximum]
	_boss_meter.max_value = maximum
	_boss_meter.value = health


func _process(_delta: float) -> void:
	if not _stick or not _stick.is_visible_in_tree():
		return
	var duel = get_parent()
	if not "arena" in duel:
		return
	var field = duel.arena
	var chest: Vector2
	if "_stage" in field:
		chest = field._stage._project(field.knight.position,1.05)
	elif "lake" in field:
		var pos: Vector3 = field.lake.to_water(field.knight.position,field.bounds)
		chest = field.lake.camera.unproject_position(pos + Vector3.UP*1.05)
		chest *= Vector2(1024,576) / Vector2(field._world_view.size)
	else:
		chest = field._project(field.knight.position,1.05)
	var radius := _stick.size.x*.5
	var gap := chest.distance_to(_stick.get_rect().get_center())
	_stick.modulate.a = lerpf(.29,1.,smoothstep(radius*.82,radius*1.68,gap))
