@tool
extends Node2D

enum Model { TIMBER_HOUSE, STONE_HOUSE, TAVERN, FENCE, TREE, BARREL, CART, BOWL, ROPE, STONES, POST, WELL }

const TIMBER := [
	preload("res://assets/exploration/tikhiy_brod/timber_cottage.webp"),
	preload("res://assets/exploration/tikhiy_brod/timber_tower.webp"),
	preload("res://assets/exploration/tikhiy_brod/timber_barn.webp"),
]
const STONE := [
	preload("res://assets/exploration/tikhiy_brod/stone_cottage.webp"),
	preload("res://assets/exploration/tikhiy_brod/stone_farmhouse.webp"),
]
const INN := preload("res://assets/exploration/tikhiy_brod/tavern.webp")
const PROPS := {
	Model.BARREL: preload("res://assets/exploration/tikhiy_brod/barrel.webp"),
	Model.BOWL: preload("res://assets/exploration/tikhiy_brod/bowl.webp"),
	Model.CART: preload("res://assets/exploration/tikhiy_brod/cart.webp"),
	Model.ROPE: preload("res://assets/exploration/tikhiy_brod/ring_post.webp"),
	Model.TREE: preload("res://assets/exploration/tikhiy_brod/alder.webp"),
	Model.WELL: preload("res://assets/exploration/tikhiy_brod/well.webp"),
}

@export var model := Model.TIMBER_HOUSE:
	set(value):
		model = value
		queue_redraw()
@export var footprint := Vector2(200.0, 95.0):
	set(value):
		footprint = value
		queue_redraw()
@export var variation := 0:
	set(value):
		variation = value
		queue_redraw()
@export var artwork: Texture2D:
	set(value):
		artwork = value
		queue_redraw()
@export var artwork_scale := 1.0:
	set(value):
		artwork_scale = value
		queue_redraw()
@export var fence_end := Vector2(100.0, 0.0):
	set(value):
		fence_end = value
		queue_redraw()


func _draw() -> void:
	if artwork != null:
		var size := artwork.get_size() * artwork_scale
		draw_texture_rect(artwork, Rect2(Vector2(-size.x * 0.5, -size.y), size), false)
		return

	match model:
		Model.TIMBER_HOUSE:
			_draw_building(TIMBER[posmod(variation, TIMBER.size())])
		Model.STONE_HOUSE:
			_draw_building(STONE[posmod(variation, STONE.size())])
		Model.TAVERN:
			_draw_building(INN)
		Model.FENCE:
			_draw_fence()
		Model.STONES:
			_draw_stones()
		Model.POST:
			_draw_post()
		_:
			_draw_prop()


func _draw_building(texture: Texture2D) -> void:
	var width := footprint.x * 1.34
	var height := width * texture.get_height() / texture.get_width()
	var bounds := Rect2(Vector2(-width * 0.51, -height + 4.0), Vector2(width, height))
	_shadow(Vector2(25.0, -13.0), Vector2(footprint.x * 0.56, footprint.y * 0.27), 0.26)
	if model == Model.TAVERN:
		_draw_lamp_pool(bounds.position + Vector2(width * 0.30, height + 13))
	draw_texture_rect(texture, bounds, false)
	if model == Model.TAVERN:
		_draw_tavern_sign(bounds.position + bounds.size * Vector2(0.31, 0.51), width)


func _draw_prop() -> void:
	var texture: Texture2D = PROPS[model]
	var width := footprint.x * 1.18
	match model:
		Model.CART:
			width = footprint.x * 1.36
		Model.BOWL:
			width = footprint.x * 1.38
		Model.ROPE:
			width = footprint.x * 1.68
		Model.TREE:
			width = footprint.y * texture.get_width() / texture.get_height()
	var height := width * texture.get_height() / texture.get_width()
	_shadow(Vector2(width * 0.11, -2.0), Vector2(width * 0.46, width * 0.14), 0.24)
	if model == Model.TREE and variation % 2 != 0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
	var tint := Color.WHITE
	if model == Model.TREE:
		tint = Color("#bfc9d4") if variation % 3 == 0 else Color("#d0d2ce")
	draw_texture_rect(texture, Rect2(Vector2(-width * 0.5, -height), Vector2(width, height)), false, tint)
	draw_set_transform(Vector2.ZERO)


func _shadow(center: Vector2, radius: Vector2, opacity: float) -> void:
	draw_set_transform(center, -0.11, radius / radius.x)
	for i: int in range(3):
		draw_circle(Vector2.ZERO, radius.x * (1.0 - i * 0.17), Color(0.06, 0.07, 0.10, opacity * 0.33), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_lamp_pool(center: Vector2) -> void:
	draw_set_transform(center, -0.13, Vector2(1.0, 0.46))
	for i: int in range(9):
		var color := Color(0.89, 0.63, 0.28, 0.023 + i * 0.003)
		draw_circle(Vector2.ZERO, 66.0 - i * 6.2, color, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	for i: int in range(4):
		var point := center + Vector2(-5.0 + i * 4.0, 3.0 + i * 5.0)
		draw_line(point, point + Vector2(9.0 - i, -1.5), Color("#cd9a5874"), 1.0, true)


func _draw_tavern_sign(at: Vector2, width: float) -> void:
	var size := Vector2(width * 0.29, width * 0.062)
	draw_line(at + Vector2(8, 0), at + Vector2(8, -10), Color("#302522"), 2.0, true)
	draw_line(at + Vector2(size.x - 8, 0), at + Vector2(size.x - 8, -10), Color("#302522"), 2.0, true)
	draw_rect(Rect2(at + Vector2(1, 2), size), Color("#1718219c"))
	draw_rect(Rect2(at, size), Color("#42332c"))
	draw_rect(Rect2(at + Vector2.ONE, size - Vector2.ONE * 2.0), Color("#80674c"), false, 1.0)
	var font := ThemeDB.fallback_font
	var font_size := int(size.y * 0.68)
	var label := "Т_ВЕРНА"
	var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	draw_string(font, at + Vector2((size.x - text_width) * 0.5, size.y * 0.76), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#e4c795"))


func _draw_fence() -> void:
	var length := fence_end.length()
	var count := maxi(1, ceili(length / 49.0))
	for i: int in range(count):
		var start := fence_end * float(i) / count
		var finish := fence_end * (i + 1.0) / count
		draw_line(start + Vector2(2, 4), finish + Vector2(2, 4), Color("#22232b83"), 8.0, true)
		for rail: float in [-12.0, -26.0]:
			var offset := Vector2(0, rail)
			draw_line(start + offset - Vector2(0, 2), finish + offset + Vector2(0, 1), Color("#4a3e39"), 5.0, true)
			draw_line(start + offset - Vector2(0, 3.4), finish + offset - Vector2(0, 1.0), Color("#7a6960"), 1.8, true)
		var tip := start + Vector2(-1, -34)
		draw_line(start + Vector2(0, 1), tip, Color("#4a403c"), 7.3, true)
		draw_line(start + Vector2(-2, -1), tip + Vector2(-1, 0), Color("#847268"), 2.15, true)
		draw_line(tip + Vector2(-3, 0), tip + Vector2(3, 0), Color("#a18b75"), 2.4, true)


func _draw_stones() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = variation + 294
	for i: int in range(6):
		var point := Vector2(random.randf_range(-15.0, 15.0), random.randf_range(-7.0, 7.0))
		var radius := random.randf_range(2.5, 6.2)
		var shape := PackedVector2Array([point + Vector2(-radius, 1), point + Vector2(-radius * 0.4, -radius * 0.82),
			point + Vector2(radius * 0.57, -radius * 0.74), point + Vector2(radius, 0.5),
			point + Vector2(radius * 0.11, radius * 0.54)])
		draw_colored_polygon(shape, Color("#6d7376").lightened(random.randf_range(0.02, 0.22)))
		draw_polyline(PackedVector2Array([shape[4], shape[0], shape[1]]), Color("#a5a5a1"), 0.8, true)
		draw_polyline(PackedVector2Array([shape[2], shape[3], shape[4]]), Color("#32343b"), 1.0, true)


func _draw_post() -> void:
	draw_line(Vector2.ZERO, Vector2(0, -40), Color("#51463e"), 6.0, true)
	draw_line(Vector2(-2, 0), Vector2(-2, -40), Color("#807161"), 1.7, true)
	var board := PackedVector2Array([Vector2(-39, -37), Vector2(26, -37), Vector2(38, -29),
		Vector2(27, -22), Vector2(-38, -23)])
	draw_colored_polygon(board, Color("#6b5c50"))
	draw_line(board[0], board[1], Color("#9b8871"), 1.1, true)
	draw_string(ThemeDB.fallback_font, Vector2(-34, -26), "ТИХИЙ БРОД", HORIZONTAL_ALIGNMENT_LEFT,
		66, 9, Color("#ddd2bd"))
