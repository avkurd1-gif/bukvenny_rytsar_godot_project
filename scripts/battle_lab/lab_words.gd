extends RefCounted

var settings: Dictionary
var pool: Array[Dictionary] = []
var deck: Array[Dictionary] = []
var reviews: Dictionary = {}
var shown := 0


func setup(config: Dictionary, source: Array) -> void:
	settings = config
	var allowed: Array = config["pool"]
	var seen: Dictionary = {}
	for item: Variant in source:
		if not item is Dictionary:
			continue
		var full := String(item.get("fullWord", "")).strip_edges().to_lower()
		if not allowed.has(full) or seen.has(full):
			continue
		var mask := String(item.get("word", "")).strip_edges()
		var answers: Array = item.get("answers", [])
		if mask.count("_") != 1 or answers.size() != 1 or mask.replace("_", String(answers[0])).to_lower() != full:
			continue
		seen[full] = true
		pool.append(item)
	reset()


func reset() -> void:
	shown = 0
	reviews.clear()
	deck = pool.duplicate()
	deck.shuffle()


func next(force_opening := false) -> Dictionary:
	shown += 1
	if shown == 1 or force_opening:
		return _prepare(settings["opening"])
	for key: String in reviews.keys():
		var review: Dictionary = reviews[key]
		if shown >= int(review["at"]):
			reviews.erase(key)
			return _prepare(review["question"])
	if deck.is_empty():
		deck = pool.duplicate()
		deck.shuffle()
	# Keep pending review words out of the regular draw until they are due.
	for index: int in range(deck.size() - 1, -1, -1):
		var question: Dictionary = deck[index]
		if not reviews.has(String(question["fullWord"]).to_upper()):
			deck.remove_at(index)
			return _prepare(question)
	return _prepare(settings["opening"])


func remember(question: Dictionary) -> void:
	reviews[question["fullWord"]] = {"at": shown + int(settings["retry_after"]) + 1, "question": question}


func _prepare(source: Dictionary) -> Dictionary:
	var correct := String(source["answers"][0]).to_upper()
	var options: Array[String] = [correct]
	var distractors: Array[String] = []
	for item: Variant in source.get("options", []):
		var letter := String(item).to_upper()
		if letter != correct and not distractors.has(letter):
			distractors.append(letter)
	distractors.shuffle()
	for item: Variant in settings["extra_letters"]:
		var letter := String(item).to_upper()
		if letter != correct and not distractors.has(letter):
			distractors.append(letter)
	for letter: String in distractors:
		if options.size() >= int(settings["options"]):
			break
		options.append(letter)
	options.shuffle()
	return {
		"word": String(source["word"]).to_upper(), "fullWord": String(source["fullWord"]).to_upper(),
		"answers": [correct], "options": options,
	}
