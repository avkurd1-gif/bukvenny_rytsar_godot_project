extends SceneTree
## Run from the imported Godot project with --headless --script <this file>.

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const DIRECTORY := "res://assets/battle_lab/fighters/klaksa/"
const CORE := [Vector2(103, 63), Vector2(102, 61), Vector2(106, 59), Vector2(104, 64)]
const NEIGHBORS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


func _initialize() -> void:
	var art := Image.load_from_file(ProjectSettings.globalize_path(DIRECTORY + "front.png"))
	var frame_size := Vector2i(Sprites.TILE)
	if art == null or art.get_size() != frame_size * Vector2i(CORE.size(), 1):
		push_error("Unexpected dimensions for the Klyaksa atlas.")
		quit(1)
		return
	var atlas := Image.create_empty(art.get_width(), art.get_height(), false, Image.FORMAT_RGBA8)
	for pose: int in CORE.size():
		var rect := Rect2i(Sprites.region(pose))
		var surface := _bake_frame(art.get_region(rect), CORE[pose])
		atlas.blit_rect(surface, Rect2i(Vector2i.ZERO, rect.size), rect.position)
	var output := DIRECTORY + "front_relief.res"
	var result := ResourceSaver.save(ImageTexture.create_from_image(atlas), output, ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		push_error("Cannot save %s: %s" % [output, error_string(result)])
	quit(0 if result == OK else 1)


func _bake_frame(art: Image, core: Vector2) -> Image:
	var size := art.get_size()
	var height := PackedFloat32Array()
	var distance := PackedFloat32Array()
	height.resize(size.x * size.y)
	distance.resize(height.size())
	for y: int in size.y:
		for x: int in size.x:
			if art.get_pixel(x, y).a >= .7:
				distance[y * size.x + x] = 9.0
	for y: int in range(1, size.y - 1):
		for x: int in range(1, size.x - 1):
			var id := y * size.x + x
			distance[id] = minf(distance[id], 1.0 + minf(distance[id - 1], distance[id - size.x]))
	for y: int in range(size.y - 2, 0, -1):
		for x: int in range(size.x - 2, 0, -1):
			var id := y * size.x + x
			distance[id] = minf(distance[id], 1.0 + minf(distance[id + 1], distance[id + size.x]))
	for y: int in range(1, size.y - 1):
		for x: int in range(1, size.x - 1):
			var id := y * size.x + x
			if distance[id] == 0.0:
				continue
			var pixel := art.get_pixel(x, y)
			var lightness := _local_luminance(art, Vector2i(x, y), pixel.get_luminance())
			var cap := (Vector2(x, y) - core) / Vector2(40, 35)
			var dome := maxf(0.0, 1.0 - cap.length_squared())
			height[id] = 17.0 * dome * dome + lightness * 8.0
	var map := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y: int in range(1, size.y - 1):
		for x: int in range(1, size.x - 1):
			var id := y * size.x + x
			var pixel := art.get_pixel(x, y)
			var normal := Vector3(-(height[id + 1] - height[id - 1]) * .5,
				-(height[id + size.x] - height[id - size.x]) * .5, 1.0).normalized()
			var chroma := maxf(pixel.r, pixel.b) - pixel.g
			var wet := smoothstep(.14, .58, maxf(pixel.r, pixel.b))
			var broad_surface := smoothstep(1.0, 5.0, distance[id])
			var base := 1.0 - smoothstep(124.0, 137.0, y)
			var color_mask := smoothstep(.08, .33, chroma)
			var highlights := 1.0 - smoothstep(.72, .96, pixel.get_luminance())
			map.set_pixel(x, y, Color(normal.x * .5 + .5, normal.y * .5 + .5,
				broad_surface * base * color_mask * highlights, wet))
	return map


func _local_luminance(art: Image, point: Vector2i, center: float) -> float:
	var sum := center * 4.0
	for offset: Vector2i in NEIGHBORS:
		var sample := art.get_pixelv(point + offset)
		sum += sample.get_luminance() if sample.a >= .7 else center
	return sum * .125
