extends RefCounted

enum Phase { INPUT, ANIMATION, RESULT, WON, LOST }

const HERO_MAX := 100
const DAMAGE := 20

var encounter: Dictionary
var questions: Array[Dictionary] = []
var deck: Array[Dictionary] = []
var question: Dictionary
var entered: Array[String] = []
var result: Dictionary = {}
var phase := Phase.INPUT
var hero_hp := HERO_MAX
var enemy_hp := 0


func start(profile: Dictionary, dictionary: Dictionary) -> void:
	encounter = profile
	questions = _read_questions(dictionary, String(profile["opening"]["fullWord"]))
	restart()


func restart() -> void:
	hero_hp = HERO_MAX
	enemy_hp = int(encounter["enemyHp"])
	deck = questions.duplicate()
	deck.shuffle()
	question = encounter["opening"]
	_reset_turn()


func _reset_turn() -> void:
	entered.clear()
	result = {}
	phase = Phase.INPUT


func ready() -> bool:
	return phase == Phase.INPUT and entered.size() == question["answers"].size()


func enter(letter: String) -> bool:
	if phase != Phase.INPUT or ready() or not question["options"].has(letter):
		return false
	entered.append(letter)
	return true


func erase() -> bool:
	if phase != Phase.INPUT or entered.is_empty():
		return false
	entered.pop_back()
	return true


func submit() -> Dictionary:
	if not ready():
		return {}
	var correct := true
	for index: int in entered.size():
		if entered[index] != question["answers"][index]:
			correct = false
	phase = Phase.ANIMATION
	result = {
		"correct": correct,
		"word": String(question["fullWord"]),
		"lethal": (enemy_hp if correct else hero_hp) <= DAMAGE,
		"heavy": not correct and enemy_hp <= int(encounter.get("heavyThreshold", 0)),
		"applied": false,
	}
	return result


func impact() -> void:
	if phase != Phase.ANIMATION or result["applied"]:
		return
	result["applied"] = true
	if result["correct"]:
		enemy_hp = maxi(0, enemy_hp - DAMAGE)
	else:
		hero_hp = maxi(0, hero_hp - DAMAGE)


func finish() -> void:
	if phase != Phase.ANIMATION:
		return
	impact()
	phase = Phase.RESULT
	if enemy_hp == 0:
		phase = Phase.WON
	elif hero_hp == 0:
		phase = Phase.LOST


func next() -> bool:
	if phase != Phase.RESULT:
		return false
	if deck.is_empty():
		deck = questions.duplicate()
		deck.shuffle()
	if deck.is_empty():
		return false
	question = deck.pop_back().duplicate(true)
	question["options"].shuffle()
	_reset_turn()
	return true


static func _read_questions(dictionary: Dictionary, opening: String) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var used := {opening: true}
	var pattern := RegEx.create_from_string("^[А-ЯЁ_]{3,11}$")
	var letter_pattern := RegEx.create_from_string("^[А-ЯЁ]$")
	for bucket: Variant in dictionary.values():
		if not bucket is Array:
			continue
		for entry: Variant in bucket:
			if not entry is Dictionary or not entry.get("answers") is Array or not entry.get("options") is Array:
				continue
			var masked := String(entry.get("word", "")).strip_edges().to_upper()
			var full_word := String(entry.get("fullWord", "")).strip_edges().to_upper()
			if pattern.search(masked) == null or used.has(full_word):
				continue
			var options: Array[String] = []
			for value: Variant in entry["options"]:
				var letter := String(value).to_upper()
				if not options.has(letter) and letter_pattern.search(letter) != null:
					options.append(letter)
			var answers: Array[String] = []
			for value: Variant in entry["answers"]:
				answers.append(String(value).to_upper())
			if options.size() < 2 or options.size() > 6 or answers.is_empty() or answers.size() > 3:
				continue
			if masked.count("_") != answers.size():
				continue
			var reconstructed := ""
			var blank := 0
			for character: String in masked:
				if character == "_":
					reconstructed += answers[blank] if options.has(answers[blank]) else "_"
					blank += 1
				else:
					reconstructed += character
			if reconstructed == full_word:
				used[full_word] = true
				pool.append({"word": masked, "fullWord": full_word, "answers": answers, "options": options})
	return pool
