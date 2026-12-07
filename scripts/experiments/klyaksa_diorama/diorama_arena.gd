extends "res://scripts/battle_lab/klyaksa_arena.gd"

const LakeWorld := preload("res://scenes/experiments/KlyaksaLake.tscn")
const VIEW_SIZE := Vector2i(1024, 576)

var lake: Node3D


func _ready() -> void:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.handle_input_locally = false
	viewport.gui_disable_input = true
	add_child(viewport)
	lake = LakeWorld.instantiate()
	viewport.add_child(lake)
	var display := TextureRect.new()
	display.texture = viewport.get_texture()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(display)


func _draw() -> void:
	pass


func set_camera(pitch: float, zoom: float, height: float) -> void:
	lake.set_framing(pitch, zoom, height, bounds, knight.radius)


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if is_visible_in_tree() and is_instance_valid(lake) and boss != null:
		lake.sync(self, delta)
