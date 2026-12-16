extends RefCounted
class_name WordManager

const DeveloperWords := preload("res://scripts/story/developer_words.gd")


# Здесь после загрузки будет находиться вся база слов.
var database: Dictionary = {}


# Если что-то пошло не так, сюда записываем понятную причину.
var last_error: String = ""


# ============================================================
# ЗАГРУЗКА СЛОВАРЯ
# ============================================================

func load_database() -> bool:
	print("")
	print("========================================")
	print("ЗАГРУЗКА СЛОВАРЯ")
	print("========================================")

	last_error = ""
	if FileAccess.file_exists(DeveloperWords.MAIN_PATH):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(DeveloperWords.MAIN_PATH))
		if saved is Dictionary and not saved.is_empty():
			database = saved
			return true

	# Сначала ищем словарь там, где он должен лежать.
	var path: String = "res://data/words.json"

	if not FileAccess.file_exists(path):
		print("По стандартному пути файл не найден:")
		print(path)
		print("Пробую найти words.json внутри проекта...")

		path = _find_words_file("res://")

	# Если даже поиском не нашли.
	if path.is_empty():
		last_error = "Файл words.json не найден в проекте."

		push_error(last_error)

		print(last_error)
		print("========================================")
		return false

	print("Словарь найден:")
	print(path)

	# ========================================================
	# ОТКРЫВАЕМ ФАЙЛ
	# ========================================================

	var file: FileAccess = FileAccess.open(
		path,
		FileAccess.READ
	)

	if file == null:
		last_error = "Godot нашёл words.json, но не смог его открыть."

		push_error(last_error)

		print(last_error)
		return false

	var json_text: String = file.get_as_text()

	print("Размер файла:")
	print(json_text.length())

	if json_text.is_empty():
		last_error = "Файл words.json пустой."

		push_error(last_error)

		print(last_error)
		return false

	# ========================================================
	# ЧИТАЕМ JSON
	# ========================================================

	var json: JSON = JSON.new()

	var parse_error: Error = json.parse(
		json_text
	)

	if parse_error != OK:
		var error_line: int = json.get_error_line()
		var error_message: String = json.get_error_message()

		last_error = (
			"Ошибка JSON. Строка %d: %s"
			% [
				error_line,
				error_message
			]
		)

		push_error(last_error)

		print(last_error)
		return false

	var parsed: Variant = json.data

	# Наша база должна выглядеть как:
	#
	# {
	#     "а": [...],
	#     "и": [...],
	#     "к": [...]
	# }
	#
	# Поэтому корень должен быть Dictionary.

	if not (parsed is Dictionary):
		last_error = (
			"words.json прочитан, "
			+ "но корневой объект не Dictionary."
		)

		push_error(last_error)

		print(last_error)
		return false

	database = parsed as Dictionary

	# ========================================================
	# ПРОВЕРЯЕМ, ЧТО СЛОВА ДЕЙСТВИТЕЛЬНО ЕСТЬ
	# ========================================================

	var total_words: int = 0

	for key: Variant in database.keys():
		if database[key] is Array:
			var words: Array = database[key] as Array

			total_words += words.size()

			print(
				"Буква ",
				str(key).to_upper(),
				": ",
				words.size(),
				" слов"
			)

	if total_words == 0:
		last_error = "Словарь загружен, но в нём нет слов."

		push_error(last_error)

		print(last_error)
		return false

	print("----------------------------------------")
	print("СЛОВАРЬ УСПЕШНО ЗАГРУЖЕН")
	print("Всего слов: ", total_words)
	print("Групп: ", database.size())
	print("========================================")
	print("")

	return true


# ============================================================
# АВТОМАТИЧЕСКИЙ ПОИСК words.json
# ============================================================
#
# Нужен, чтобы тебе не приходилось разбираться,
# куда случайно попал файл после копирования.
#
# Функция проходит по папкам проекта и ищет words.json.

func _find_words_file(
	root_path: String
) -> String:

	var directory: DirAccess = DirAccess.open(
		root_path
	)

	if directory == null:
		return ""

	directory.list_dir_begin()

	while true:
		var item_name: String = directory.get_next()

		if item_name.is_empty():
			break

		# Скрытые папки пропускаем.
		if item_name.begins_with("."):
			continue

		var full_path: String = root_path.path_join(
			item_name
		)

		if directory.current_is_dir():

			var found: String = _find_words_file(
				full_path
			)

			if not found.is_empty():
				directory.list_dir_end()
				return found

		else:
			if item_name.to_lower() == "words.json":
				directory.list_dir_end()
				return full_path

	directory.list_dir_end()

	return ""


# ============================================================
# ДОСТУПНЫЕ НАЧАЛЬНЫЕ БУКВЫ
# ============================================================

func available_letters() -> Array[String]:

	var result: Array[String] = []

	for key: Variant in database.keys():

		if database[key] is Array:

			var words: Array = database[key] as Array

			if not words.is_empty():
				result.append(
					str(key)
				)

	result.sort()

	return result


# ============================================================
# СКОЛЬКО СЛОВ ДОСТУПНО
# ============================================================

func count_words_for_letters(
	letters: Array[String]
) -> int:

	var total: int = 0

	for letter: String in letters:

		if database.has(letter):

			if database[letter] is Array:

				var words: Array = (
					database[letter] as Array
				)

				total += words.size()

	return total


# ============================================================
# СОБИРАЕМ ПУЛ СЛОВ
# ============================================================

func get_words_for_letters(
	letters: Array[String]
) -> Array:

	var pool: Array = []

	# Если буквы не указаны,
	# используем весь словарь.

	if letters.is_empty():

		for key: Variant in database.keys():

			if database[key] is Array:

				var words: Array = (
					database[key] as Array
				)

				pool.append_array(
					words
				)

		return pool


	# Если буквы указаны,
	# берём только соответствующие группы.

	for letter: String in letters:

		if database.has(letter):

			if database[letter] is Array:

				var words: Array = (
					database[letter] as Array
				)

				pool.append_array(
					words
				)

	return pool


# ============================================================
# ВЫБИРАЕМ СЛУЧАЙНЫЕ СЛОВА ДЛЯ БОЯ
# ============================================================

func pick_random_words(
	count: int,
	letters: Array[String] = []
) -> Array:

	var source: Array = get_words_for_letters(
		letters
	)

	var pool: Array = source.duplicate(
		true
	)

	pool.shuffle()

	var amount: int = mini(
		count,
		pool.size()
	)

	return pool.slice(
		0,
		amount
	)
