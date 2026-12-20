extends MeshInstance3D

const Arena := preload("res://scripts/battle_lab/klyaksa_arena.gd")
const Hazards := preload("res://scripts/battle_lab/lab_hazards.gd")
const INK := Color("#1a172a")
const LILAC := Color("#a28bb8")
const GOLD := Color("#ffd178")
const WATER := Color("#8bb8ec")
const GROUND := .025
const Drops := preload("res://scripts/experiments/klyaksa_diorama/ink_drop_sprites.gd")
const TentacleArt := preload("res://scripts/battle_lab/lab_ink_tentacle.gd")
const RIBBON_EDGES := [-1.0, -.77, -.43, -.30, .11, .75, 1.0]
const RIBBON_COLORS := [TentacleArt.OUTLINE, TentacleArt.LIT_INK, TentacleArt.REFLECTION,
	TentacleArt.LIT_INK, TentacleArt.BODY, TentacleArt.OUTLINE]

var _mesh := ImmediateMesh.new()
var _drawing := false
var _drops := Drops.new()


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/experiments/klyaksa_diorama/lake_effects.gdshader")
	material_override = material
	mesh = _mesh
	add_child(_drops)


func animate(world, arena: Arena, feet: Vector3, cue: Dictionary, ground_scale: float, surface_wakes: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_mesh.clear_surfaces()
	_drops.begin(world.camera)
	_drawing = false
	if not surface_wakes:
		_disc(feet, .40, Color("#070f1bc4"))

	var clock := arena._clock
	var wake := fposmod(clock * 2.7, 1.0)
	if not surface_wakes and not arena.walk.is_zero_approx():
		_ring(feet + Vector3(-arena.walk.x, 0, -arena.walk.y) * wake * .52,
			.19 + wake * .36, .014, Color(WATER, (1.0 - wake) * .60))
	if not cue.is_empty():
		var warning_time := arena._warning_time(cue)
		var progress := clampf(1.0 - (float(cue["at"]) - arena.elapsed) / warning_time, 0, 1)
		_attack(world, arena, cue, progress, true, ground_scale)
	for impact: Dictionary in arena.hazards.areas:
		var progress := clampf(inverse_lerp(float(impact["start"]), float(impact["end"]), arena.elapsed), 0, 1)
		_attack(world, arena, impact, progress, false, ground_scale)
	for drop: Dictionary in arena.bullets:
		var point: Vector3 = world.to_water(drop["position"], arena.bounds)
		var velocity: Vector2 = drop["velocity"]
		var radius := float(drop["radius"]) * ground_scale
		_disc(point, radius, Color("#10092392"))
		_drops.draw_drop(point + Vector3.UP * (.19 + .12 * sin(clock * 7.0 + point.x)),
			Vector3(velocity.x, .6, velocity.y), radius)
	if arena.defeat_progress > 0.0:
		var drift := arena.defeat_progress
		_ring(Vector3(0, 0, -4.10), 1.0 + drift * 2.2, .034, Color(LILAC, sin(drift * PI) * .67))
	if arena.spell_progress >= 0.0:
		var release: float = world.sword_release_progress()
		var blade: Vector3 = world.sword_tip_at(feet, minf(arena.spell_progress, release))
		_strike(blade, arena.spell_progress, release)
	if _drawing:
		_mesh.surface_end()
	_drops.finish()


func _attack(world, arena: Arena, cue: Dictionary, progress: float, warning: bool,
		ground_scale: float) -> void:
	var clock := arena._clock
	var potency := lerpf(.53, 1.0, progress) if warning else 1.0 - smoothstep(.46, 1.0, progress)
	var eye: Vector3 = world.camera.global_position
	if cue["swing"] == "lane":
		var lane := Hazards.box(cue["box"], arena.bounds)
		var vertical: bool = cue["axis"] == "v"
		var direction := Vector2.DOWN if vertical else Vector2.RIGHT
		if cue.get("side", -1) == 1:
			direction = -direction
		var length := absf(lane.size.dot(direction))
		var radius := absf(lane.size.dot(direction.orthogonal())) * ground_scale * .50
		var from: Vector3 = world.to_water(lane.get_center() - direction * length * .48, arena.bounds)
		var to: Vector3 = world.to_water(lane.get_center() + direction * length * .48, arena.bounds)
		var count := maxi(3, ceili(length / 69.0))
		for beat: int in count:
			_bubbles(from.lerp(to, (beat + .5) / count), radius * .83, clock + beat * .35, potency)
		if not warning:
			_tentacle(eye, from, to, radius * .52, sin(progress * PI) * .83 + .15,
				potency, 1.0 if vertical else -1.0)
		return

	var point: Vector3 = world.to_water(cue["center"], arena.bounds)
	var radius := float(cue["area_radius"]) * ground_scale
	var overhead: bool = cue["swing"] == "overhead"
	var side := float(cue.get("side", -1.0))
	if overhead:
		_disc(point, radius, Color("#130b20", potency * .78))
		_ring(point, radius * (.91 + .05 * sin(clock * 6.0)), .019, Color(LILAC, potency * .69))
		var root := Vector3(3.1 * side, 0, -4.35)
		if warning:
			var stretch := smoothstep(.23, .95, progress)
			if stretch > .03:
				_tentacle(eye, root, root.lerp(point, stretch), .30, (1.2 + stretch * 2.5) * (1.0 - .64 * smoothstep(.84, 1.0, progress)),
					potency, side, 1.0 - smoothstep(.88, 1.0, progress))
		else:
			_tentacle(eye, root, point.lerp(root, smoothstep(.16, 1.0, progress) * .87),
				.31, .78 + progress * 1.8, potency, side)
	else:
		_bubbles(point, radius, clock, potency)
		if not warning:
			var reach := smoothstep(.0, .22, progress) * (1.0 - smoothstep(.45, 1.0, progress))
			_tentacle(eye, point, point + Vector3(.76 * side, 2.38, -.34) * reach,
				radius * .62 * reach, reach * .42, potency, side)
	if not warning:
		var burst := int(cue.get("splash_burst", 1))
		var size_scale := arena._radius(cue) / float(arena.settings["projectile_radius"])
		_splash(point, radius, progress, potency, burst, size_scale)


func _bubbles(at: Vector3, radius: float, clock: float, opacity: float) -> void:
	for i: int in 5:
		var fraction := fposmod(clock * (1.39 + .13 * i) + i * .25, 1.0)
		var angle := i * 2.399 + floorf(clock * 1.39 + i) * .37
		var point := at + Vector3(cos(angle), 0, sin(angle)) * radius * (.18 + .47 * (i % 3) / 2.0)
		var bubble := (.045 + fraction * .13) * (1.0 + .30 * sin(i * 1.2))
		_ring(point, bubble, .026, Color(WATER, (1.0 - fraction) * opacity * .94))
		if fraction < .42:
			_drops.draw_drop(point + Vector3.UP * (.037 + fraction * .29), Vector3.UP, bubble * .73, opacity * .72)
	_ring(at, radius * (.46 + fposmod(clock * .98, 1.0) * .50), .020, Color(LILAC, opacity * .42))


func _splash(at: Vector3, radius: float, age: float, fade: float, burst: int, size_scale: float) -> void:
	_ring(at, radius * (.25 + age * 1.18), .027, Color(WATER, fade * .70))
	var count := 9 * burst
	for i: int in count:
		var angle := TAU * i / float(count) + .28
		var axis := Vector3(cos(angle), 0, sin(angle))
		var lift := sin(age * PI) * (.43 + .30 * sin(i * 2.16))
		var point := at + axis * (age * radius * (1.30 + .36 * sin(i))) + Vector3.UP * lift
		_drops.draw_drop(point, axis * .67 + Vector3.UP, maxf(.04, radius * .13 * fade) * size_scale, fade)


func _tentacle(eye: Vector3, from: Vector3, to: Vector3, width: float, crest: float,
		fade: float, side: float, raised_tip := 0.0) -> void:
	if fade < .015 or width < .015 or (from.distance_squared_to(to) < .001 and crest < .02):
		return
	var previous := PackedVector3Array()
	# A flat, painted ribbon remains at the attack's world position and still
	# depth-tests against characters and rocks.
	var curve := minf(.48, from.distance_to(to) * .35) * side
	for section: int in range(15):
		var t := section / 14.0
		var angle := PI * t
		var point := from.lerp(to, t) + Vector3.UP * (pow(sin(angle), .85) * crest + raised_tip * t * 1.25)
		point.x += sin(angle * 1.42) * curve
		point.y += GROUND
		var tangent := to - from + Vector3(curve * cos(angle * 1.42) * PI * 1.42,
			crest * cos(angle) * PI + raised_tip * 1.25, 0)
		var across := (eye - point).cross(tangent).normalized()
		var half_width := width * lerpf(.66, 1.0, smoothstep(0.0, .20, t)) * maxf(.027, pow(1.0 - t, .82))
		var strip := PackedVector3Array()
		for edge: float in RIBBON_EDGES:
			strip.append(point + across * edge * half_width)
		if not previous.is_empty():
			for band: int in RIBBON_COLORS.size():
				var tint := Color(RIBBON_COLORS[band], fade)
				if band == 2 and section in [4, 5, 9]:
					tint = Color(TentacleArt.GLINT, fade * .88)
				_triangle(previous[band], strip[band], strip[band + 1], tint)
				_triangle(previous[band], strip[band + 1], previous[band + 1], tint)
		previous = strip


func _strike(from: Vector3, age: float, release: float) -> void:
	var target := Vector3(0, 1.08, -4.10)
	if age < release:
		var wave := age / release
		var forward := from.direction_to(target)
		for i: int in 14:
			var beat := i / 13.0
			var rotation := -.7 + beat * (1.2 + wave * 2.8)
			var edge := from + forward.rotated(Vector3.UP, rotation) * (.44 + wave * .98)
			_droplet(edge + Vector3.UP * sin(rotation) * .29, forward, .05 + wave * .058, wave)
		return
	if age < .74:
		var travel := inverse_lerp(release, .74, age)
		var point := from.lerp(target, ease(travel, .83)) + Vector3.UP * sin(travel * PI) * .52
		var axis := from.direction_to(target)
		for i: int in 7:
			_droplet(point - axis * i * .18, axis, .21 * (1.0 - i * .115), 1.0 - i * .12, GOLD)
		return
	var spread := clampf(inverse_lerp(.74, 1.0, age), 0.0, 1.0)
	_ring(Vector3(0, 0, -4.1), .30 + spread * 2.4, .036, Color(GOLD, 1.0 - spread))
	for i: int in 12:
		var axis := Vector3(cos(i * 2.399), .34 + .50 * sin(i * 5.0), sin(i * 2.399)).normalized()
		_droplet(target + axis * (.15 + spread * 1.40), axis, .11, 1.0 - spread, GOLD)


func _droplet(at: Vector3, axis: Vector3, radius: float, opacity: float, color := LILAC) -> void:
	var side := axis.cross(Vector3.BACK).normalized() * radius
	if side.is_zero_approx():
		side = Vector3.RIGHT * radius
	var up := axis.cross(side).normalized() * radius
	var nose := at + axis * radius * .69
	var tail := at - axis * radius * 1.94
	var middle := [at + side, at + up, at - side, at - up]
	for index: int in 4:
		var next := (index + 1) % 4
		var tint := Color(INK.lerp(color, .44 if index > 1 else .87), opacity)
		_triangle(nose, middle[index], middle[next], tint)
		_triangle(tail, middle[next], middle[index], tint.darkened(.38))


func _ring(at: Vector3, radius: float, width: float, color: Color) -> void:
	for step: int in 32:
		var a := _floor_vector(TAU * step / 32.0)
		var b := _floor_vector(TAU * (step + 1) / 32.0)
		var center := at + Vector3.UP * (GROUND + .015)
		_triangle(center + a * radius, center + b * radius, center + a * (radius + width), color)
		_triangle(center + a * (radius + width), center + b * radius, center + b * (radius + width), color)


func _disc(at: Vector3, radius: float, color: Color, squash := 1.0) -> void:
	var center := at + Vector3.UP * GROUND
	for step: int in 24:
		var a := _floor_vector(TAU * step / 24.0) * Vector3(radius, 0, radius * squash)
		var b := _floor_vector(TAU * (step + 1) / 24.0) * Vector3(radius, 0, radius * squash)
		_triangle(center, center + a, center + b, color)


func _floor_vector(angle: float) -> Vector3:
	return Vector3(cos(angle), 0, sin(angle))


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	if not _drawing:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_drawing = true
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(a)
	_mesh.surface_add_vertex(b)
	_mesh.surface_add_vertex(c)
