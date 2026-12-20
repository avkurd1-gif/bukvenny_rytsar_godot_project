extends RefCounted

const MAIN_PATH := "user://letter_knight_main_words.json"
const SAVE_PATH := "user://letter_knight_developer_words.json"
const ALPHABET := "абвгдеёжзийклмнопрстуфхцчшщъыьэюя"
# The final Slovozhor phase needs a separate pickup for each letter.
const MAX_WORD_LENGTH := 14
const MAX_OPTIONS := 5

var rows: Array[Dictionary] = []
var save_path := SAVE_PATH


func load_saved() -> Error:
	if not FileAccess.file_exists(save_path):
		return OK
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not saved is Array:
		return ERR_FILE_CORRUPT
	rows.clear()
	for item: Variant in saved:
		if not item is Dictionary or not item.get("word") is String or not _is_word(item["word"]):
			continue
		if not item.get("hidden") is Array or not item.get("wrong") is Array:
			continue
		var row := {"word": item["word"], "hidden": [], "wrong": []}
		for slot: Variant in item["hidden"]:
			if (slot is int or slot is float) and slot == int(slot) and slot >= 0 and slot < row["word"].length():
				if not row["hidden"].has(int(slot)):
					row["hidden"].append(int(slot))
		for letter: Variant in item["wrong"]:
			if letter is String and letter.length() == 1 and (ALPHABET + "_").contains(letter):
				if not row["wrong"].has(letter):
					row["wrong"].append(letter)
		var original: Variant = item.get("original")
		if original is Dictionary and original.get("fullWord") == row["word"] and original.get("word") is String \
				and original.get("answers") is Array and original.get("options") is Array:
			row["original"] = original
		rows.append(row)
	return OK


func seed(source: Array) -> void:
	var existing := {}
	for row: Dictionary in rows:
		existing[row["word"]] = true
	for task: Dictionary in source:
		var word: String = task["fullWord"]
		if existing.has(word):
			continue
		var mask: String = task["word"]
		var hidden := []
		var word_index := 0
		var answer_index := 0
		for character: String in mask:
			if character == "_":
				var answer: String = task["answers"][answer_index]
				answer_index += 1
				if answer == "_":
					continue
				if word_index < word.length():
					hidden.append(word_index)
			word_index += 1
		var wrong := []
		for letter: String in task["options"]:
			if not task["answers"].has(letter):
				wrong.append(letter)
		rows.append({"word": word, "hidden": hidden, "wrong": wrong, "original": task})
		existing[word] = true


func save() -> Error:
	return _write_json(save_path, rows)


func save_as_main() -> Error:
	var ready := ready_questions()
	if ready.is_empty() or ready.size() != rows.size():
		return ERR_INVALID_DATA
	var groups := {}
	for task: Dictionary in ready:
		var initial: String = task["fullWord"][0].to_lower()
		var group: Array = groups.get(initial, [])
		group.append(task)
		groups[initial] = group
	return _write_json(MAIN_PATH, groups)


func _write_json(path: String, value: Variant) -> Error:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(value, "\t"))
	var result := file.get_error()
	file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temp, path)
	if result == OK and OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()
	return result


func import_text(text: String) -> Vector2i:
	var seen := {}
	for row: Dictionary in rows:
		seen[row["word"]] = true
	var counts := Vector2i.ZERO
	if not text.is_empty() and text.unicode_at(0) == 0xFEFF:
		text = text.substr(1)
	for line: String in text.split("\n", false):
		var word := line.strip_edges().to_lower()
		if word.is_empty():
			continue
		if not _is_word(word) or seen.has(word):
			counts.y += 1
			continue
		rows.append({"word": word, "hidden": [], "wrong": []})
		seen[word] = true
		counts.x += 1
	return counts


func _is_word(word: String) -> bool:
	if word.is_empty():
		return false
	for letter: String in word:
		if not ALPHABET.contains(letter):
			return false
	return true


func question(row: Dictionary) -> Dictionary:
	if row.has("original"):
		return row["original"]
	var full: String = row["word"]
	var mask := ""
	var answers: Array[String] = []
	var options: Array[String] = []
	for index: int in full.length():
		var letter := full[index]
		if row["hidden"].has(index):
			mask += "_"
			answers.append(letter)
			if not options.has(letter):
				options.append(letter)
		else:
			mask += letter
	for letter: String in row["wrong"]:
		if not options.has(letter):
			options.append(letter)
	return {"word": mask, "fullWord": full, "answers": answers, "options": options}


func ready_questions() -> Array:
	var ready: Array = []
	for row: Dictionary in rows:
		var task := question(row)
		if row["word"].length() <= MAX_WORD_LENGTH and not task["answers"].is_empty():
			if task["options"].size() <= MAX_OPTIONS and row["wrong"].any(func(letter): return not task["answers"].has(letter)):
				ready.append(task)
	return ready
