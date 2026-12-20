extends Node3D

const PIXELS := [
	"...................",
	"...........###.....",
	".........##ddm#....",
	".......##ddmhmm#...",
	".....##ddmmhhlmd#..",
	"..###dddddmmhlmd#..",
	"##dddddmmmmmlmd#...",
	"..###dddmmmmd##....",
	".....###dddd#......",
	"........####.......",
	"...................",
]
const COLORS := {
	"#": Color("#140d1e"), "d": Color("#35223d"), "m": Color("#644675"),
	"h": Color("#a480b2"), "l": Color("#d8b9de"),
}

var _sprites: Array[Sprite3D] = []
var _texture: ImageTexture
var _camera: Camera3D
var _used := 0


func _ready() -> void:
	var image := Image.create_empty(PIXELS[0].length(), PIXELS.size(), false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y: int in PIXELS.size():
		for x: int in PIXELS[y].length():
			var symbol: String = PIXELS[y][x]
			if COLORS.has(symbol):
				image.set_pixel(x, y, COLORS[symbol])
	_texture = ImageTexture.create_from_image(image)


func begin(camera: Camera3D) -> void:
	_camera = camera
	_used = 0


func finish() -> void:
	for index: int in range(_used, _sprites.size()):
		_sprites[index].hide()


func draw_drop(at: Vector3, velocity: Vector3, radius: float, opacity: float = 1.0) -> void:
	if opacity <= .04:
		return
	if _used >= _sprites.size():
		var node := Sprite3D.new()
		node.texture = _texture
		node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_sprites.append(node)
	var sprite := _sprites[_used]
	_used += 1
	var direction := _camera.unproject_position(at + velocity.normalized()) - _camera.unproject_position(at)
	var roll := -direction.angle() if direction.length_squared() > .01 else 0.0
	sprite.global_transform = Transform3D(_camera.global_basis.rotated(_camera.global_basis.z, roll), at)
	sprite.pixel_size = radius * .27
	sprite.modulate.a = opacity
	sprite.show()
