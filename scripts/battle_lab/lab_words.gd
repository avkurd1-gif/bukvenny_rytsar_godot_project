extends RefCounted

var pool: Array[Dictionary] = []
var deck: Array[Dictionary] = []
var entered: Array[String] = []


func setup(source: Array) -> void:
	pool.clear()
	for item: Dictionary in source:
		pool.append(item)
	reset()


func reset() -> void:
	entered.clear()
	deck = pool.duplicate()
	deck.shuffle()


func next() -> Dictionary:
	if deck.is_empty():
		reset()
	entered.clear()
	var source: Dictionary = deck.pop_back()
	var options: Array[String] = []
	for letter: String in source["options"]:
		options.append(letter.to_upper())
	options.shuffle()
	var answers: Array[String] = []
	for letter: String in source["answers"]:
		answers.append(letter.to_upper())
	return {
		"word": String(source["word"]).to_upper(),
		"fullWord": String(source["fullWord"]).to_upper(),
		"answers": answers,
		"options": options,
	}


func record(letter: String, task: Dictionary) -> bool:
	entered.append(letter)
	return entered.size() == task["answers"].size()
