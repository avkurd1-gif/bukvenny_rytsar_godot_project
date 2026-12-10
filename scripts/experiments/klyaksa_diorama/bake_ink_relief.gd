extends SceneTree
## Run from the imported Godot project with --headless --script <this file>.

const Sprites := preload("res://scripts/battle_lab/lab_battle_sprites.gd")
const DIRECTORY := "res://assets/battle_lab/fighters/klaksa/"
const INKLING_DIRECTORY := "res://assets/battle_lab/fighters/blot/"
const CORE := [Vector2(103, 63), Vector2(102, 61), Vector2(106, 59), Vector2(104, 64)]
const INKLING_CORE := [Vector2(99, 91), Vector2(98, 103), Vector2(106, 103), Vector2(99, 92)]
const IDLE_CENTER := Vector2(70, 47)
const IDLE_FRAME := Vector2i(128, 128)
const IDLE_RELIEF_FRAME := Vector2i(48, 48)
const ATTACK_FRAME := Vector2i(156, 114)
const NEIGHBORS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


func _initialize() -> void:
	var pose_frame := Vector2i(Sprites.TILE)
	var poses := _bake_atlas("front", pose_frame, pose_frame, Vector2i(CORE.size(), 1), 1.0, CORE)
	var idle := _bake_atlas("front_idle_smooth", IDLE_FRAME, IDLE_RELIEF_FRAME, Vector2i(8, 8), .79, [IDLE_CENTER])
	var attack := _bake_atlas("tentacle_attack", ATTACK_FRAME, Vector2i(48, 36), Vector2i(4, 4), .79, [Vector2(85, 40)])
	var inkling := _bake_atlas("front", pose_frame, Vector2i(64, 50), Vector2i(4, 1), .91,
		INKLING_CORE, INKLING_DIRECTORY)
	quit(0 if poses == OK and idle == OK and attack == OK and inkling == OK else 1)


func _bake_atlas(name: String, frame_size: Vector2i, relief_size: Vector2i, grid: Vector2i,
		size_ratio: float, centers: Array, directory := DIRECTORY) -> Error:
	var art := Image.load_from_file(ProjectSettings.globalize_path(directory + name + ".png"))
	if art == null or art.get_size() != frame_size * grid:
		push_error("Unexpected dimensions for the Klyaksa atlas: %s." % name)
		return ERR_INVALID_DATA
	var atlas := Image.create_empty(grid.x * relief_size.x, grid.y * relief_size.y, false, Image.FORMAT_RGBA8)
	for row: int in grid.y:
		for column: int in grid.x:
			var rect := Rect2i(Vector2i(column, row) * frame_size, frame_size)
			var center: Vector2 = centers[mini(column, centers.size() - 1)]
			var surface := _bake_frame(art.get_region(rect), center, size_ratio)
			if relief_size != frame_size:
				surface.resize(relief_size.x, relief_size.y, Image.INTERPOLATE_TRILINEAR)
			atlas.blit_rect(surface, Rect2i(Vector2i.ZERO, relief_size), Vector2i(column, row) * relief_size)
	var output := directory + name + "_relief.res"
	var result := ResourceSaver.save(ImageTexture.create_from_image(atlas), output, ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		push_error("Cannot save %s: %s" % [output, error_string(result)])
	return result


func _bake_frame(art: Image, core: Vector2, size_ratio: float) -> Image:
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
			var cap := (Vector2(x, y) - core) / (Vector2(40, 35) * size_ratio)
			var dome := maxf(0.0, 1.0 - cap.length_squared())
			height[id] = (17.0 * dome * dome + lightness * 8.0) * size_ratio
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
			var base := 1.0 - smoothstep(124.0 * size_ratio, 137.0 * size_ratio, y)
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
