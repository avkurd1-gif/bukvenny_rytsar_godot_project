extends Control

# Coordinates are local to the game viewport. Touch events already exclude
# letterboxing, so the stick stays in the same place relative to the field.
const DEAD_ZONE := .16
const TRAVEL := .61
const SWITCH_RATIO := 1.24
const NO_FINGER := -1

var four_way := false
var direction := Vector2.ZERO
var _finger := NO_FINGER
var _thumb := Vector2.ZERO


static func supported() -> bool:
	if OS.get_cmdline_user_args().has("--touch-controls") or OS.has_feature("mobile"):
		return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("navigator.maxTouchPoints > 0 || matchMedia('(pointer:coarse)').matches"))
	return DisplayServer.is_touchscreen_available()


func _init() -> void:
	name = "TouchStick"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	visibility_changed.connect(reset)
	get_window().size_changed.connect(reset)


func fit(screen: Vector2, unit: float) -> void:
	var diameter := 148.0 if screen.x < screen.y else 166.0
	size = Vector2.ONE * diameter * unit
	position = Vector2(32.0 * unit, screen.y - size.y - 27.0 * unit)
	reset()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT,
			NOTIFICATION_DISABLED, NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_PAUSED]:
		reset()


func reset() -> void:
	_finger = NO_FINGER
	_thumb = Vector2.ZERO
	direction = Vector2.ZERO
	queue_redraw()


func consume(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not can_process():
		return false
	if event is InputEventScreenTouch:
		if event.canceled or not event.pressed:
			if event.index != _finger:
				return false
			reset()
			return true
		if _finger != NO_FINGER:
			return false
		var point := make_input_local(event) as InputEventScreenTouch
		if point.position.distance_to(size * .5) > size.x * .56:
			return false
		_finger = event.index
		_move(point.position)
		return true
	if event is InputEventScreenDrag and event.index == _finger:
		# Keep following this finger even outside the base circle.
		_move((make_input_local(event) as InputEventScreenDrag).position)
		return true
	return false


func _move(point: Vector2) -> void:
	var delta := (point - size * .5) / (size.x * .5 * TRAVEL)
	_thumb = delta.limit_length()
	if delta.length() < DEAD_ZONE:
		direction = Vector2.ZERO
	elif four_way:
		# Hysteresis prevents rapid left/up switching near diagonal input.
		var horizontal := absf(delta.x) >= absf(delta.y)
		if direction.x != 0.0:
			horizontal = absf(delta.y) <= absf(delta.x) * SWITCH_RATIO
		elif direction.y != 0.0:
			horizontal = absf(delta.x) > absf(delta.y) * SWITCH_RATIO
		direction = Vector2(signf(delta.x), 0) if horizontal else Vector2(0, signf(delta.y))
	else:
		var strength := clampf((delta.length() - DEAD_ZONE) / (.80 - DEAD_ZONE), 0, 1)
		direction = delta.normalized() * strength
	queue_redraw()


func _draw() -> void:
	var r := size.x * .5
	if r <= 0.0:
		return
	var c := size * .5
	var active := _finger != NO_FINGER
	var edge := Color("#eed29dcb") if active else Color("#e0c5919a")
	var glint := Color("#ffde99")
	var peg := c + _thumb * r * TRAVEL
	draw_circle(c, r, Color("#0e122297") if active else Color("#0b122169"), true, -1, true)
	draw_arc(c, r * .985, 0, TAU, 96, edge, r * .021, true)
	draw_arc(c, r * .90, 0, TAU, 96, Color("#af9b765b"), r * .011, true)
	for i in 8:
		var ray := Vector2.RIGHT.rotated(i * PI / 4.0)
		var normal := ray.orthogonal()
		if i % 2:
			draw_line(c + ray * r * .84, c + ray * r * .90, edge, r * .02, true)
			continue
		var glow := direction.dot(ray) > .5
		var tip := c + ray * r * .80
		draw_colored_polygon(PackedVector2Array([tip + ray * r * .10, tip + normal * r * .052,
			tip - ray * r * .088, tip - normal * r * .052]), glint if glow else edge)
	if not direction.is_zero_approx():
		var a := direction.angle()
		draw_arc(c, r * .958, a - .36, a + .36, 24, glint, r * .043, true)
	draw_circle(peg + Vector2.DOWN * r * .035, r * .385, Color("#04081376"), true, -1, true)
	draw_circle(peg, r * .35, Color("#263959e6") if active else Color("#203050d5"), true, -1, true)
	draw_arc(peg, r * .345, 0, TAU, 48, edge, r * .026, true)
	draw_arc(peg, r * .30, -2.95, -.33, 24, Color("#a5c1e360"), r * .016, true)
	var star := PackedVector2Array()
	for i in 8:
		star.append(peg + Vector2.UP.rotated(i * PI / 4.0) * r * (.19 if i % 2 == 0 else .058))
	draw_colored_polygon(star, glint if active else edge)
