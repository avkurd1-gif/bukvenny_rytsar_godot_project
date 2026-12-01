extends RefCounted


static func schedule(definition: Dictionary, difficulty: Dictionary, timing: Dictionary, duration: float) -> Array[Dictionary]:
	if not definition.has("interval"):
		return _timed_schedule(definition["steps"], float(difficulty["speed"]), duration)
	var result: Array[Dictionary] = []
	var interval := float(definition["interval"]) / float(difficulty["frequency"])
	var count := maxi(1, roundi(float(definition["count"]) * float(difficulty["amount"])))
	var steps: Array = definition["steps"]
	for index: int in count:
		var fire_at := float(timing["first_shot"]) + index * interval
		if fire_at >= duration - float(timing["stop_spawning"]):
			break
		var cue: Dictionary = steps[index % steps.size()].duplicate()
		cue["at"] = fire_at
		cue["speed"] = float(definition["speed"]) * float(difficulty["speed"])
		cue["radius"] = cue.get("radius", definition.get("radius", 0))
		cue["blockable"] = cue.get("blockable", definition.get("blockable", true))
		result.append(cue)
	return result


static func _timed_schedule(steps: Array, speed: float, duration: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for step: Dictionary in steps:
		var cue := step.duplicate()
		cue["speed"] = float(step.get("speed", 1.0)) * speed
		cue["radius"] = step.get("radius", 0)
		cue["blockable"] = step.get("blockable", true)
		if cue["kind"] == "spiral":
			for ray: int in int(cue["rays"]):
				var shot := cue.duplicate()
				shot["kind"] = "ring"
				shot["rays"] = 1
				shot["at"] += float(cue["spacing"]) * ray
				shot["angle"] += float(cue["turn"]) * ray
				if ray != 0:
					shot["warning"] = .25
				if float(shot["at"]) < duration:
					result.append(shot)
		elif float(cue["at"]) < duration:
			result.append(cue)
	return result


static func point(fraction: Array, bounds: Rect2) -> Vector2:
	return bounds.position + Vector2(float(fraction[0]), float(fraction[1])) * bounds.size


static func sources(cue: Dictionary, bounds: Rect2, radius: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var reverse: bool = cue.get("reverse", false)
	if cue["kind"] == "v":
		for lane: float in cue["lanes"]:
			var start_y := bounds.end.y + radius if reverse else bounds.position.y - radius
			result.append(Vector2(bounds.position.x + bounds.size.x * lane, start_y))
	elif cue["kind"] == "h":
		for lane: float in cue["lanes"]:
			var start_x := bounds.end.x + radius if reverse else bounds.position.x - radius
			result.append(Vector2(start_x, bounds.position.y + bounds.size.y * lane))
	else:
		result.append(point(cue["origin"], bounds))
	return result
