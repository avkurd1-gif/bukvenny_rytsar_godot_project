extends Control

const ROW := Rect2(246, 70, 532, 54)
const ANSWERS := Rect2(780, 68, 228, 58)
const PALE := Color("#ece6d8")
const GOLD := Color("#ffd487")
const EDGE := Color("#526071")
const STEP := 46.0
const TILE := Vector2(40, 42)

var glyphs: Array[String] = []
var highlights: Dictionary = {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func show_word(value: String) -> void:
	show_question(value, [])


func show_question(mask: String, entered: Array[String]) -> void:
	var slots: Array[String] = []
	highlights.clear()
	var blank := 0
	for glyph: String in mask:
		if glyph != "_":
			slots.append(glyph)
			continue
		if blank < entered.size():
			highlights[slots.size()] = INF
			slots.append(entered[blank])
		else:
			slots.append("")
		blank += 1
	set_slots(slots)
	show()


func restore_word(task: Dictionary, seconds := 1.3) -> void:
	show_word(task["fullWord"])
	var blank := 0
	var slot := 0
	for glyph: String in task["word"]:
		if glyph == "_":
			var answer: String = task["answers"][blank]
			blank += 1
			if answer == "_":
				continue
			highlights[slot] = seconds
		slot += 1


func set_slots(values: Array[String], added := -1, seconds := .64) -> void:
	glyphs = values.duplicate()
	if added >= 0:
		highlights[added] = seconds
	queue_redraw()


func clear_word() -> void:
	glyphs.clear()
	highlights.clear()
	hide()


func slot_point(slot: int) -> Vector2:
	return size * .5 + Vector2((slot - (glyphs.size() - 1) * .5) * _spacing(), 0)


func _spacing() -> float:
	return minf(STEP, (size.x - 16.0) / maxi(1, glyphs.size()))


func _process(delta: float) -> void:
	if highlights.is_empty():
		return
	for slot: int in highlights.keys():
		highlights[slot] -= delta
		if highlights[slot] <= 0.0:
			highlights.erase(slot)
	queue_redraw()


func _draw() -> void:
	if glyphs.is_empty():
		return
	var font := ThemeDB.fallback_font
	var spacing := _spacing()
	var scale_factor := spacing / STEP
	var tile_size := Vector2(TILE.x * scale_factor, TILE.y)
	var card_width := spacing * (glyphs.size() - 1) + tile_size.x + 17.0
	var font_size := roundi(26.0 * scale_factor)
	draw_rect(Rect2((size.x - card_width) * .5, 0, card_width, size.y), Color("#0c1421de"))
	for index: int in glyphs.size():
		var point := slot_point(index)
		var tile := Rect2(point - tile_size * .5, tile_size)
		var glow := smoothstep(0.0, .14, float(highlights.get(index, 0.0)))
		draw_rect(tile, Color("#201f2a").lerp(Color("#552c23"), glow))
		draw_rect(tile, EDGE.lerp(GOLD, glow), false)
		var letter := glyphs[index]
		if letter.is_empty():
			var half_line := 7.0 * scale_factor
			draw_line(point + Vector2(-half_line, 9), point + Vector2(half_line, 9), Color("#918779"), 1.5)
		else:
			var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			draw_string(font, point + Vector2(-width * .5, 9.0), letter, HORIZONTAL_ALIGNMENT_LEFT,
				-1, font_size, PALE.lerp(GOLD, glow))
