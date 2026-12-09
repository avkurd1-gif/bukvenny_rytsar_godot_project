extends RefCounted

# Pixel-space forms of this one rear-facing frame, used to guide the normals.
# The original diffuse RGB and its silhouette still come directly from the atlas.
const FORMS := [
	[Vector2(64, 24), Vector2(17, 18), 13.0],
	[Vector2(48, 43), Vector2(13, 10), 8.6],
	[Vector2(80, 43), Vector2(13, 10), 8.6],
	[Vector2(42, 63), Vector2(10, 23), 5.3],
	[Vector2(83, 64), Vector2(10, 23), 5.5],
	[Vector2(37, 65), Vector2(13, 22), 4.7],
	[Vector2(63, 66), Vector2(23, 36), 9.2],
	[Vector2(50, 105), Vector2(11, 17), 6.1],
	[Vector2(74, 105), Vector2(11, 17), 6.1],
]


static func from_frame(art: Image) -> ImageTexture:
	var size := art.get_size()
	var heights := PackedFloat32Array()
	heights.resize(size.x * size.y)
	var material := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y: int in size.y:
		for x: int in size.x:
			var pixel := art.get_pixel(x, y)
			if pixel.a < .45:
				continue
			var point := Vector2(x, y)
			var curvature := 0.0
			for form: Array in FORMS:
				var relative := (point - (form[0] as Vector2)) / (form[1] as Vector2)
				var cap := maxf(0.0, 1.0 - relative.length_squared())
				curvature = maxf(curvature, float(form[2]) * cap * (1.45 - .45 * cap))
			var gold := smoothstep(.08, .27, pixel.r - pixel.b) * smoothstep(.015, .18, pixel.g - pixel.b)
			var cape := smoothstep(.13, .32, pixel.b - maxf(pixel.r, pixel.g))
			var raised_paint := _local_value(art, x, y, pixel.get_luminance())
			heights[y * size.x + x] = curvature + raised_paint * lerpf(4.5, 14.0, cape)
			material.set_pixel(x, y, Color(.5, .5, 1.0 - cape * .96, gold))
	for y: int in range(1, size.y - 1):
		for x: int in range(1, size.x - 1):
			if art.get_pixel(x, y).a < .45:
				continue
			var id := y * size.x + x
			var depth := heights[id]
			var dx := _covered_height(heights[id + 1], depth) - _covered_height(heights[id - 1], depth)
			var dy := _covered_height(heights[id + size.x], depth) - _covered_height(heights[id - size.x], depth)
			var normal := Vector3(-dx * .5, dy * .5, 1.0).normalized()
			var channels := material.get_pixel(x, y)
			material.set_pixel(x, y, Color(.5 + normal.x * .5, .5 + normal.y * .5, channels.b, channels.a))
	return ImageTexture.create_from_image(material)


static func _local_value(art: Image, x: int, y: int, fallback: float) -> float:
	var sum := 0.0
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var pixel := art.get_pixelv((Vector2i(x, y) + offset).clamp(Vector2i.ZERO, art.get_size() - Vector2i.ONE))
		sum += pixel.get_luminance() if pixel.a >= .45 else fallback
	return sum * .2


static func _covered_height(sample: float, center: float) -> float:
	return sample if sample > .001 else maxf(0.0, center - 1.2)
