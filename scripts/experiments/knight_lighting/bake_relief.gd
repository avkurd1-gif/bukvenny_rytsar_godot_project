extends SceneTree
## Run from the imported Godot project with --headless --script <this file>.
## The original atlas stays the color/alpha source. Only material data is baked.

const Relief := preload("res://scripts/experiments/knight_lighting/stand_relief.gd")
const DIRECTORY := "res://assets/battle_lab/fighters/knight/"


func _initialize() -> void:
	var lake := _bake("brod_exit_128", 128, 25, 9)
	var walk := _bake("brod_walk", 64, 13, 8)
	quit(0 if lake == OK and walk == OK else 1)


func _bake(name: String, cell: int, columns: int, rows: int) -> Error:
	var art := Image.load_from_file(ProjectSettings.globalize_path(DIRECTORY + name + ".png"))
	if art == null or art.get_size() != Vector2i(columns, rows) * cell:
		push_error("Unexpected dimensions for atlas %s." % name)
		return ERR_INVALID_DATA
	var surface := Image.create_empty(art.get_width(), art.get_height(), false, Image.FORMAT_RGBA8)
	for row: int in rows:
		var count := 16 if row == 8 else columns
		for column: int in count:
			var rect := Rect2i(Vector2i(column, row) * cell, Vector2i.ONE * cell)
			var facing := 2 if row == 8 else row % 4
			var frame := Relief.from_frame(art.get_region(rect), facing)
			surface.blit_rect(frame, Rect2i(Vector2i.ZERO, rect.size), rect.position)
	var output := DIRECTORY + name + "_relief.res"
	var result := ResourceSaver.save(ImageTexture.create_from_image(surface), output, ResourceSaver.FLAG_COMPRESS)
	if result == OK:
		print(output)
	else:
		push_error("Cannot save %s: %s" % [output, error_string(result)])
	return result
