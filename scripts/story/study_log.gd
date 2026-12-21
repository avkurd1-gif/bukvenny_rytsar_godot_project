extends RefCounted

const PATH := "user://knight_study_v1.json"

static func load_data() -> Dictionary:
	if FileAccess.file_exists(PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary and data.get("words") is Dictionary:
			return data
	return {"wins":0,"losses":0,"words":{}}

static func record(task: Dictionary, correct: bool) -> void:
	var data := load_data()
	var word := String(task.fullWord).to_lower()
	var entry: Dictionary = data.words.get(word,{"right":0,"wrong":0})
	var key := "right" if correct else "wrong"
	entry[key] = int(entry[key])+1
	entry.last_wrong = not correct
	data.words[word] = entry
	_write(data)

static func battle(won: bool) -> void:
	var data := load_data()
	var key := "wins" if won else "losses"
	data[key] = int(data.get(key,0))+1
	_write(data)

static func _write(data: Dictionary) -> void:
	var file := FileAccess.open(PATH+".tmp",FileAccess.WRITE)
	if not file:
		push_warning("Не удалось открыть файл статистики.")
		return
	var ok := file.store_string(JSON.stringify(data))
	file.close()
	if not ok or DirAccess.rename_absolute(PATH+".tmp",PATH)!=OK:
		push_warning("Не удалось сохранить статистику.")
	elif OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()
