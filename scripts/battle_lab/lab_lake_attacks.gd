extends RefCounted

const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const Tentacle := preload("res://scripts/battle_lab/lab_ink_tentacle.gd")
const Water := preload("res://scripts/battle_lab/lab_water_fx.gd")


static func warning(canvas: CanvasItem, cue: Dictionary, bounds: Rect2, elapsed: float,
		seconds: float, clock: float, preview: bool) -> void:
	var progress := clampf(1.0 - (float(cue["at"]) - elapsed) / seconds, 0.0, 1.0)
	var strength := lerpf(.48, .98, smoothstep(0.0, .90, progress))
	strength *= 1.1 if preview else 1.0
	match String(cue["swing"]):
		"rise":
			Water.bubbles(canvas, cue["center"], float(cue["area_radius"]) * .95, clock, strength)
		"overhead":
			var center: Vector2 = cue["center"]
			var radius := float(cue["area_radius"])
			var root := _shore(bounds, float(cue.get("side", -1.0)))
			_landing_shadow(canvas, center, radius, strength, clock)
			var extent := smoothstep(.18, .90, progress)
			if extent > .02:
				var fall := smoothstep(.78, 1.0, progress)
				Tentacle.draw(canvas, root, root.lerp(center, extent), 32.0 * extent, 29.0,
					74.0 * extent, strength, 86.0 * extent * (1.0 - fall))
				Water.bubbles(canvas, root, 21.0, clock, strength * .70)
		"lane":
			var lane := Hazards.box(cue["box"], bounds)
			_lane_bubbles(canvas, lane, _axis(cue), clock, strength)


static func impact(canvas: CanvasItem, cue: Dictionary, bounds: Rect2, elapsed: float, clock: float) -> void:
	var progress := inverse_lerp(float(cue["start"]), float(cue["end"]), elapsed)
	var fade := 1.0 - smoothstep(.54, 1.0, progress)
	match String(cue["swing"]):
		"rise":
			var center: Vector2 = cue["center"]
			var radius := float(cue["area_radius"])
			var sign := float(cue.get("side", -1.0))
			var height := smoothstep(.0, .23, progress) * (1.0 - smoothstep(.44, .99, progress))
			Water.splash(canvas, center, Vector2.DOWN, radius * .82, progress)
			Tentacle.draw(canvas, center, center + Vector2(18.0 * sign, -8.0) * height, radius * .76,
				15.0 * sign, 18.0 * height, fade, 94.0 * height)
		"overhead":
			var center: Vector2 = cue["center"]
			var radius := float(cue["area_radius"])
			var root := _shore(bounds, float(cue.get("side", -1.0)))
			var withdrawal := smoothstep(.19, .94, progress)
			_landing_shadow(canvas, center, radius, .88, clock, fade)
			Water.splash(canvas, center, root.direction_to(center), radius * .91, progress)
			Tentacle.draw(canvas, root, center.lerp(root, withdrawal * .90), 33.0, 27.0,
				lerpf(43.0, 76.0, withdrawal), fade, 54.0 * withdrawal)
		"lane":
			var lane := Hazards.box(cue["box"], bounds)
			var axis := _axis(cue)
			var length := absf(lane.size.dot(axis))
			var width := absf(lane.size.dot(axis.orthogonal()))
			var first := lane.get_center() - axis * (length * .5 - 4.0)
			var last := lane.get_center() + axis * (length * .5 - 4.0)
			var crest := sin(clampf(progress, 0.0, 1.0) * PI)
			_lane_bubbles(canvas, lane, axis, clock, fade * .77)
			Water.splash(canvas, first, axis, width * .54, progress)
			Tentacle.draw(canvas, first, last, width * .81, 10.0 * (1.0 + crest),
				18.0 + crest * 36.0, .44 + fade * .56, crest * 24.0)


static func _shore(bounds: Rect2, side: float) -> Vector2:
	return Vector2(bounds.get_center().x + bounds.size.x * .21 * side, bounds.position.y + 48.0)


static func _axis(cue: Dictionary) -> Vector2:
	var direction := Vector2.DOWN if cue["axis"] == "v" else Vector2.RIGHT
	return direction * -1.0 if cue.get("side", -1.0) == 1 else direction


static func _lane_bubbles(canvas: CanvasItem, lane: Rect2, axis: Vector2, clock: float, strength: float) -> void:
	var length := absf(lane.size.dot(axis))
	var width := absf(lane.size.dot(axis.orthogonal()))
	var count := maxi(2, ceili(length / 64.0))
	for index: int in count:
		var step := (float(index) + .5) / count - .5
		var sway := sin(index * 2.4 + clock * 4.1) * width * .17
		var point := lane.get_center() + axis * step * length + axis.orthogonal() * sway
		Water.bubbles(canvas, point, width * .38, clock + index * .157, strength)


static func _landing_shadow(canvas: CanvasItem, center: Vector2, radius: float, strength: float,
		clock: float, opacity := 1.0) -> void:
	canvas.draw_circle(center, radius, Color("#21122b", (.50 + .39 * strength) * opacity))
	canvas.draw_circle(center, radius * .84, Color("#080610", (.53 + .40 * strength) * opacity))
	# Broken reflections at the edge of the shadow stand out even on dark water.
	for index: int in range(4):
		var start := .30 + index * 1.61
		var glint := sin(clock * 10.0 + index * 1.8) * .13
		canvas.draw_arc(center, radius * (.94 + glint * .09), start, start + .30 + glint, 6,
			Color("#cf9ede", strength * (.72 + glint) * opacity), 2.4, true)
