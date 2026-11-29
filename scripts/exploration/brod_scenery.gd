@tool
extends Node2D

enum Model { TIMBER_HOUSE, STONE_HOUSE, TAVERN, FENCE, TREE, BARREL, CART, BOWL, ROPE, STONES, POST, WELL }

@export var model := Model.TIMBER_HOUSE:
	set(value):
		model = value
		queue_redraw()
@export var footprint := Vector2(200.0, 95.0):
	set(value):
		footprint = value
		queue_redraw()
@export var variation := 0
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

	var random := RandomNumberGenerator.new()
	random.seed = variation + 294
	match model:
		Model.TIMBER_HOUSE, Model.STONE_HOUSE, Model.TAVERN:
			_draw_house(random)
		Model.FENCE:
			_draw_fence()
		Model.TREE:
			_draw_tree(random)
		Model.BARREL:
			_draw_barrel()
		Model.CART:
			_draw_cart()
		Model.BOWL:
			_draw_bowl()
		Model.ROPE:
			_draw_rope()
		Model.STONES:
			_draw_stones(random)
		Model.POST:
			_draw_post()
		Model.WELL:
			_draw_well()


func _face(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i: int in range(30):
		points.append(center + Vector2.from_angle(i * TAU / 30.0) * radius)
	draw_colored_polygon(points, color)


func _draw_house(random: RandomNumberGenerator) -> void:
	var left := -footprint.x * 0.5
	var right := footprint.x * 0.5
	var depth := footprint.y
	var eave := -footprint.x * 0.41
	var gabled := eave - footprint.x * 0.30
	var side := clampf(depth * 0.28, 12.0, 41.0)
	var masonry := model != Model.TIMBER_HOUSE
	var wall := Color("#555855") if masonry else Color("#62615a")
	var timber := Color("#332f2c")
	var slate := Color("#424950").lerp(Color("#373c41"), random.randf())
	var shadow := Color("#1b2225a0")

	_face([Vector2(left - 12, 7), Vector2(right + 17, 8), Vector2(right + side + 22, -depth + 7),
		Vector2(left + side - 10, -depth + 8)], shadow)
	_face([Vector2(left, 0), Vector2(right, 0), Vector2(right, eave), Vector2(left, eave)], wall)
	_face([Vector2(right, 0), Vector2(right + side, -depth), Vector2(right + side, -depth + eave),
		Vector2(right, eave)], wall.darkened(0.26))
	draw_rect(Rect2(left, eave, footprint.x, absf(eave)), Color("#282a29"), false, 2.0)

	var rows := int(absf(eave) / 9.0)
	for row: int in range(rows):
		var y := -5.0 - row * 9.0
		var x := left + random.randf_range(0.0, 12.0)
		while x < right - 3.0:
			var block := minf(right - x - 1.0, random.randf_range(10.0, 22.0))
			if masonry or row < 2:
				var tint := wall.lightened(random.randf_range(-0.12, 0.16))
				draw_rect(Rect2(x + 0.7, y - 3.0, block - 0.4, 6.8), tint)
				draw_line(Vector2(x + 1.0, y + 4.2), Vector2(x + block - 0.5, y + 4.2), Color("#282d2b"), 0.85)
			else:
				draw_line(Vector2(x, y), Vector2(x + block * 0.65, y + 1.9), Color("#86857848"), 1.0)
			x += block + 2.0

	if not masonry:
		for fraction: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var x := lerpf(left, right, fraction)
			draw_line(Vector2(x, eave), Vector2(x, -10), timber, 6.0, true)
			if fraction < 1.0:
				draw_line(Vector2(x, -11), Vector2(x + footprint.x * 0.24, eave + 2), timber, 4.4, true)
		draw_line(Vector2(left, -14), Vector2(right, -14), timber, 5.7, true)
		draw_line(Vector2(left, eave + 6), Vector2(right, eave + 6), timber, 5.7, true)

	var door_width := 36.0 if model == Model.TAVERN else 27.0
	var door_height := minf(-eave * 0.92, 66.0)
	var door_x := footprint.x * 0.12 if model == Model.TAVERN else -footprint.x * 0.12
	draw_rect(Rect2(door_x - door_width * 0.5 - 3.0, -door_height, door_width + 6, door_height), Color("#252829"))
	draw_rect(Rect2(door_x - door_width * 0.5, -door_height + 5.0, door_width, door_height - 5.0), Color("#3b3630"))
	for i: int in range(4):
		var x := door_x + (i / 4.0 - 0.38) * door_width
		draw_line(Vector2(x, 0), Vector2(x, -door_height + 7.0), Color("#242626"), 1.25)
	draw_circle(Vector2(door_x + door_width * 0.28, -door_height * 0.43), 1.6, Color("#88867c"), true, -1.0, true)
	for i: int in range(2):
		draw_rect(Rect2(door_x - door_width * 0.62 - i * 3, i * 4.0, door_width * 1.24 + i * 6, 4.0),
			Color("#414642").darkened(i * 0.10))

	for fraction: float in [-0.34, 0.32]:
		var x := footprint.x * fraction
		var y := eave * 0.55
		draw_rect(Rect2(x - 10, y - 13, 20, 27), Color("#343936"))
		draw_rect(Rect2(x - 7, y - 12, 14, 22), Color("#151d22"))
		draw_line(Vector2(x - 7, y), Vector2(x + 7, y), Color("#41443d"), 1.2)
		draw_line(Vector2(x, y - 12), Vector2(x, y + 10), Color("#41443d"), 1.2)
		draw_line(Vector2(x - 12, y + 14), Vector2(x + 12, y + 14), Color("#72746a"), 2.7)

	var roof_left := Vector2(left - 10.0, eave - 2)
	var roof_right := Vector2(right + 11.0, eave - 2)
	var ridge_left := Vector2(left + side * 0.6 - 8.0, gabled)
	var ridge_right := Vector2(right + side * 0.6 + 9.0, gabled)
	var back_right := Vector2(right + side + 12.0, eave - depth - 6)
	var back_left := Vector2(left + side - 8.0, eave - depth - 6)
	_face([back_left, back_right, ridge_right, ridge_left], slate.darkened(0.30))
	_face([roof_left, roof_right, ridge_right, ridge_left], slate)
	_face([roof_right, back_right, ridge_right], wall.darkened(0.28))
	var courses := maxi(4, int(roof_left.distance_to(ridge_left) / 8.0))
	for row: int in range(courses):
		var factor := float(row) / courses
		var edge_left := roof_left.lerp(ridge_left, factor)
		var edge_right := roof_right.lerp(ridge_right, factor)
		var next_left := roof_left.lerp(ridge_left, (row + 1.0) / courses)
		var next_right := roof_right.lerp(ridge_right, (row + 1.0) / courses)
		draw_line(edge_left, edge_right, Color("#262d33"), 1.35, true)
		var tile_count := int(footprint.x / 14.0)
		for i: int in range(tile_count):
			var fraction := (i + 0.24 + (row % 2) * 0.42) / tile_count
			var start := edge_left.lerp(edge_right, fraction)
			var finish := next_left.lerp(next_right, fraction + random.randf_range(-0.008, 0.008))
			draw_line(start, finish, Color("#2d353b"), 1.3, true)
			draw_line(start + Vector2(2.0, -1.4), start + Vector2(random.randf_range(6, 11), -1.4),
				slate.lightened(random.randf_range(0.08, 0.28)), 0.85, true)

	draw_line(ridge_left, ridge_right, slate.lightened(0.34), 2.0, true)
	draw_line(roof_left, roof_right, Color("#202a31"), 4.0, true)
	draw_line(roof_right, back_right, Color("#2a3130"), 2.0, true)
	var chimney := ridge_left.lerp(ridge_right, 0.72)
	draw_rect(Rect2(chimney + Vector2(-8, -20), Vector2(16, 27)), Color("#4a4d48"))
	draw_rect(Rect2(chimney + Vector2(-10, -21), Vector2(20, 5)), Color("#6b6c60"))
	if model == Model.TAVERN:
		_draw_tavern(door_x, door_height)


func _draw_tavern(door_x: float, door_height: float) -> void:
	var lamp := Vector2(door_x - 35.0, -door_height - 8.0)
	for i: int in range(12, 0, -1):
		var size := i * 5.1
		_ellipse(lamp, Vector2(size * 1.15, size), Color(0.99, 0.64, 0.25, 0.019 + (12 - i) * 0.004))
		_ellipse(Vector2(lamp.x + 10.0, 11.0), Vector2(size * 1.12, size * 0.37),
			Color(0.99, 0.68, 0.31, 0.011 + (12 - i) * 0.002))
	draw_line(lamp + Vector2(-9, -11), lamp + Vector2(2, -11), Color("#252b29"), 3.0)
	draw_rect(Rect2(lamp + Vector2(-5, -9), Vector2(10, 17)), Color("#292a24"))
	draw_rect(Rect2(lamp + Vector2(-3, -5), Vector2(6, 11)), Color("#f6c475"))
	draw_line(lamp + Vector2(0, -5), lamp + Vector2(0, 6), Color("#b97c43"), 1.3)

	var board := Vector2(door_x - 64.0, -door_height - 31.0)
	draw_line(board + Vector2(13, -13), board + Vector2(13, 0), Color("#232b2b"), 2.0)
	draw_line(board + Vector2(90, -13), board + Vector2(90, 0), Color("#232b2b"), 2.0)
	draw_rect(Rect2(board, Vector2(103, 24)), Color("#45352a"))
	draw_rect(Rect2(board + Vector2(1, 1), Vector2(101, 22)), Color("#a18d68"), false, 1.0)
	draw_string(ThemeDB.fallback_font, board + Vector2(8, 17), "Т_ВЕРНА", HORIZONTAL_ALIGNMENT_LEFT,
		87, 17, Color("#e3cf9d"))


func _draw_fence() -> void:
	var length := fence_end.length()
	var count := maxi(1, ceili(length / 40.0))
	for i: int in range(count):
		var start := fence_end * float(i) / count
		var finish := fence_end * (i + 1.0) / count
		draw_line(start + Vector2(0, 3), finish + Vector2(1, 3), Color("#252c2b"), 6.0, true)
		for rail: float in [-12.0, -26.0]:
			var offset := Vector2(0, rail)
			draw_line(start + offset, finish + offset, Color("#353832"), 4.5, true)
			draw_line(start + offset - Vector2(0, 2), finish + offset - Vector2(0, 2), Color("#656257"), 1.1, true)
		draw_line(start + Vector2(0, 1), start + Vector2(1, -34), Color("#353b36"), 6.0, true)
		draw_line(start + Vector2(-1, -1), start + Vector2(0, -33), Color("#646359"), 1.8, true)
		draw_circle(start + Vector2(0, -34), 2.2, Color("#6c685b"), true, -1.0, true)


func _draw_tree(random: RandomNumberGenerator) -> void:
	var height := footprint.y
	_ellipse(Vector2(22, 3), Vector2(50, 14), Color("#222c2b8c"))
	var trunk := Color("#353a35")
	var crown := Vector2(-10, -height * 0.65)
	draw_line(Vector2.ZERO, crown, trunk, 12.0, true)
	draw_line(Vector2(-2, 0), crown + Vector2(-2, 0), Color("#606156"), 2.5, true)
	for i: int in range(8):
		var start := crown.lerp(Vector2.ZERO, i * 0.065)
		var end := start + Vector2(random.randf_range(-48.0, 55.0), random.randf_range(-64.0, -31.0))
		draw_line(start, end, trunk, (8.0 - i * 0.62), true)
		for j: int in range(3):
			var sprout := start.lerp(end, (j + 2.1) * 0.20)
			var tip := end + Vector2(random.randf_range(-17.0, 19.0), random.randf_range(-17.0, 6.0))
			draw_line(sprout, tip, trunk.lightened(0.10), 1.9, true)
			if (i + j) % 4 == 0:
				var canopy := PackedVector2Array()
				for k: int in range(17):
					var spread := random.randf_range(0.60, 1.11)
					canopy.append(tip + Vector2.from_angle(k * TAU / 17.0) * Vector2(24, 13) * spread)
				draw_colored_polygon(canopy, Color("#2f403ba0"))


func _draw_barrel() -> void:
	_ellipse(Vector2(10, 4), Vector2(28, 9), Color("#1e242580"))
	_face([Vector2(-16, -42), Vector2(16, -42), Vector2(20, -24), Vector2(14, -3),
		Vector2(-14, -3), Vector2(-20, -24)], Color("#51483a"))
	for x: int in range(-12, 14, 5):
		draw_line(Vector2(x, -38), Vector2(x * 1.21, -22), Color("#6b5c48"), 1.2, true)
		draw_line(Vector2(x * 1.21, -22), Vector2(x, -4), Color("#302e2b"), 1.0, true)
	_ellipse(Vector2(0, -42), Vector2(16, 7), Color("#6d6251"))
	_ellipse(Vector2(0, -42), Vector2(13, 5), Color("#433e34"))
	for y: float in [-31.0, -12.0]:
		draw_arc(Vector2(0, y), 18, 0, PI, 20, Color("#262f33"), 4.0, true)


func _draw_cart() -> void:
	_ellipse(Vector2(1, -3), Vector2(84, 25), Color("#1a2125aa"))
	for x: float in [-40.0, 45.0]:
		var center := Vector2(x, -24)
		draw_arc(center, 24, 0, TAU, 32, Color("#2b302f"), 6, true)
		draw_arc(center, 21, 0, TAU, 32, Color("#6b6456"), 2, true)
		for i: int in range(8):
			draw_line(center, center + Vector2.from_angle(i * TAU / 8.0) * 20, Color("#665b48"), 1.7, true)
		draw_circle(center, 5.0, Color("#363d3c"), true, -1.0, true)
	_face([Vector2(-67, -40), Vector2(57, -40), Vector2(75, -74), Vector2(-48, -74)], Color("#494135"))
	_face([Vector2(-67, -40), Vector2(57, -40), Vector2(57, -54), Vector2(-67, -54)], Color("#6b5c49"))
	var rail := Color("#82735c")
	draw_line(Vector2(-67, -54), Vector2(57, -54), rail, 3.5, true)
	draw_line(Vector2(-48, -74), Vector2(75, -74), rail.darkened(0.16), 3.5, true)
	for i: int in range(7):
		var x := -61.0 + i * 18.0
		draw_line(Vector2(x, -48), Vector2(x + 16, -72), Color("#423a31"), 2.2)
	draw_line(Vector2(57, -50), Vector2(105, -56), rail, 4.5, true)
	draw_line(Vector2(70, -72), Vector2(114, -77), rail.darkened(0.27), 4.5, true)


func _draw_bowl() -> void:
	_ellipse(Vector2(0, 2), Vector2(34, 12), Color("#1d2527a0"))
	var frame := Color("#5d6054")
	draw_line(Vector2(-29, 1), Vector2(-25, -62), frame, 5.5, true)
	draw_line(Vector2(29, 1), Vector2(25, -62), frame.darkened(0.20), 5.5, true)
	draw_line(Vector2(-30, -62), Vector2(29, -62), frame.lightened(0.20), 4.2, true)
	draw_line(Vector2(0, -61), Vector2(0, -46), Color("#8b8b73"), 2.2, true)
	_face([Vector2(-21, -39), Vector2(21, -39), Vector2(13, -24), Vector2(6, -20),
		Vector2(-9, -20), Vector2(-14, -25)], Color("#777b75"))
	_ellipse(Vector2(0, -40), Vector2(22, 8), Color("#a5aaa3"))
	_ellipse(Vector2(0, -39), Vector2(19, 5), Color("#454b4b"))
	draw_line(Vector2(-14, -25), Vector2(11, -23), Color("#b4bdba"), 1.3, true)


func _draw_rope() -> void:
	_ellipse(Vector2(5, 1), Vector2(14, 5), Color("#252b27"))
	draw_line(Vector2.ZERO, Vector2(0, -52), Color("#626053"), 8.0, true)
	draw_line(Vector2(-2, 0), Vector2(-2, -52), Color("#797363"), 1.5, true)
	draw_arc(Vector2(0, -24), 7.5, 0.0, TAU, 20, Color("#b2b3a7"), 2.8, true)


func _draw_stones(random: RandomNumberGenerator) -> void:
	for i: int in range(7):
		var point := Vector2(random.randf_range(-16, 16), random.randf_range(-8, 8))
		var radius := random.randf_range(2.0, 5.8)
		_ellipse(point + Vector2(0, 1), Vector2(radius + 1, radius * 0.66), Color("#242928"))
		_face([point + Vector2(-radius, 0), point + Vector2(-radius * 0.35, -radius * 0.65),
			point + Vector2(radius * 0.57, -radius * 0.70), point + Vector2(radius, radius * 0.21),
			point + Vector2(radius * 0.15, radius * 0.55)], Color("#94978e").darkened(random.randf_range(0.08, 0.35)))


func _draw_post() -> void:
	draw_line(Vector2.ZERO, Vector2(0, -40), Color("#524d42"), 5.0, true)
	_face([Vector2(-37, -36), Vector2(25, -36), Vector2(37, -29), Vector2(25, -22),
		Vector2(-37, -22)], Color("#55564e"))
	draw_string(ThemeDB.fallback_font, Vector2(-33, -26), "ТИХИЙ БРОД", HORIZONTAL_ALIGNMENT_LEFT,
		65, 9, Color("#c3c3ae"))


func _draw_well() -> void:
	_ellipse(Vector2.ZERO, Vector2(37, 16), Color("#232a2e"))
	_ellipse(Vector2(0, -8), Vector2(35, 14), Color("#494e4d"))
	_ellipse(Vector2(0, -20), Vector2(35, 14), Color("#6b706a"))
	_ellipse(Vector2(0, -20), Vector2(27, 9), Color("#172126"))
	draw_arc(Vector2(0, -20), 28, 0.2, 2.7, 22, Color("#333b37"), 1.5, true)
	draw_line(Vector2(-23, -14), Vector2(-23, -53), Color("#575246"), 5.0, true)
	draw_line(Vector2(23, -14), Vector2(23, -53), Color("#575246"), 5.0, true)
	draw_line(Vector2(-25, -53), Vector2(25, -53), Color("#686153"), 4.0, true)
