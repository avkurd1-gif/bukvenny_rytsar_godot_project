extends "res://scripts/battle_lab/klyaksa_arena.gd"

const LakeWorld := preload("res://scenes/experiments/KlyaksaLake.tscn")
const VIEW_SIZE := Vector2i(1024, 576)

var lake: Node3D
var _world_view: SubViewport
var _miniature := false
var _render_density := 1.0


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
	if OS.has_feature("web"):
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
		var quality := int(settings["quality"])
		_render_density = [.70, .90, 1.0, 1.12][quality] * (float(settings["render_scale"]) * .01)
		_fit_render_target()
		_world_view.positional_shadow_atlas_size = [512, 1024, 2048][int(settings["shadows"])]
	return lake.apply_view_settings(settings, bounds, knight.radius)


func _fit_render_target() -> void:
	if not _miniature:
		return
	var density := _render_density
	if OS.has_feature("web"):
		var output := Vector2(get_window().size) / Vector2(VIEW_SIZE)
		# The battle is letterboxed. Size the 3D viewport to its displayed
		# footprint while keeping the interface on the main canvas.
		var display_density := maxf(.52, minf(output.x, output.y) * 1.12)
		density = minf(density, display_density)
	var target := Vector2i(16, 9) * maxi(8, roundi(density * 64.0))
	if _world_view.size != target:
		_world_view.size = target


func _process(delta: float) -> void:
	super._process(delta)
	scale = Vector2.ONE
	if is_visible_in_tree() and is_instance_valid(lake) and boss != null:
		lake.sync(self, delta)
