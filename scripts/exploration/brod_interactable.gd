@tool
extends Area2D

signal activated(interaction: Area2D)

@export var reach := 58.0
@export var marker := true
@export var marker_offset := Vector2.ZERO

var prompt := ""
var focused := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	var shape := CircleShape2D.new()
	shape.radius = reach
	var collider := CollisionShape2D.new()
	collider.shape = shape
	add_child(collider)


func set_focused(value: bool) -> void:
	if focused != value:
		focused = value
		queue_redraw()


func interact() -> void:
	if not prompt.is_empty():
		activated.emit(self)


func _draw() -> void:
	if not marker or (prompt.is_empty() and not Engine.is_editor_hint()):
		return
	var color := Color("#9dbdc9")
	color.a = 0.78 if focused else 0.38
	var width := 1.7 if focused else 1.1
	draw_set_transform(marker_offset, 0.0, Vector2(1.0, 0.55))
	draw_arc(Vector2.ZERO, 19.5, 0.26, 2.87, 22, color, width, true)
	draw_arc(Vector2.ZERO, 19.5, 3.40, 6.01, 22, color, width, true)
