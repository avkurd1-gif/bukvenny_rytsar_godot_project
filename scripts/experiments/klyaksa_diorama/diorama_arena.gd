extends "res://scripts/battle_lab/klyaksa_arena.gd"

const LakeWorld := preload("res://scenes/experiments/KlyaksaLake.tscn")
const RenderResolution := preload("res://scripts/experiments/render_resolution.gd")

var lake: Node3D
var _world_view: SubViewport
var _miniature := false
var _render_scale := 1.0


func _ready() -> void:
	_world_view = SubViewport.new()
	_fit_render_target()
	_world_view.own_world_3d = true
	_world_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_world_view.handle_input_locally = false
	_world_view.gui_disable_input = true
	add_child(_world_view)
	lake = LakeWorld.instantiate()
	_world_view.add_child(lake)
	var display := TextureRect.new()
	display.texture = _world_view.get_texture()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(display)
	get_window().size_changed.connect(_fit_render_target)


func _draw() -> void:
	pass


func enable_miniature() -> void:
	_miniature = true
	lake.enable_miniature()


func render_opening_frame() -> void:
	lake.sync(self, 0.0)
	_world_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func finish_opening_render() -> void:
	_world_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func apply_view_settings(settings: Dictionary) -> float:
	if _miniature:
		_render_scale = float(settings["render_scale"]) * .01
		_fit_render_target()
		_world_view.positional_shadow_atlas_size = [512, 1024, 2048][int(settings["shadows"])]
	return lake.apply_view_settings(settings, bounds, knight.radius)


func _fit_render_target() -> void:
	if not is_inside_tree():
		return
	_world_view.size = RenderResolution.fit(get_window().size, _render_scale)


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if is_visible_in_tree() and is_instance_valid(lake) and boss != null:
		lake.sync(self, delta)
