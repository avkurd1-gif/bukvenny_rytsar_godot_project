extends "res://scripts/battle_lab/klyaksa_arena.gd"

const LakeWorld := preload("res://scenes/experiments/KlyaksaLake.tscn")
const VIEW_SIZE := Vector2i(1024, 576)

var lake: Node3D
var _world_view: SubViewport
var _miniature := false


func _ready() -> void:
	_world_view = SubViewport.new()
	_world_view.size = VIEW_SIZE
	_world_view.own_world_3d = true
	_world_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_world_view.handle_input_locally = false
	_world_view.gui_disable_input = true
	add_child(_world_view)
	lake = LakeWorld.instantiate()
	_world_view.add_child(lake)
	var display := TextureRect.new()
	display.texture = _world_view.get_texture()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(display)


func _draw() -> void:
	pass


func enable_miniature() -> void:
	_miniature = true
	lake.enable_miniature()


func apply_view_settings(settings: Dictionary) -> float:
	if _miniature:
		var quality := int(settings["quality"])
		var density: float = [.70, .90, 1.0, 1.12][quality] * (float(settings["render_scale"]) * .01)
		_world_view.size = Vector2i(VIEW_SIZE * density)
		_world_view.positional_shadow_atlas_size = [512, 1024, 2048][int(settings["shadows"])]
	return lake.apply_view_settings(settings, bounds, knight.radius)


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if is_visible_in_tree() and is_instance_valid(lake) and boss != null:
		lake.sync(self, delta)
