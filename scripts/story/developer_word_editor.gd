extends PanelContainer

signal back_requested
signal battle_requested

const Bank := preload("res://scripts/story/developer_words.gd")
const WIDTHS := [270, 155, 220]
const GOLD := Color("#f0ca8e")

var bank: Bank
var _table: VBoxContainer
var _status: Label
var _battle: Button
var _apply_main: Button
var _dialog: FileDialog
var _web_callback: JavaScriptObject


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#141c2b")
	surface.set_content_margin_all(18)
	add_theme_stylebox_override("panel", surface)
	theme = _make_theme()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	add_child(body)

	var toolbar := HFlowContainer.new()
	body.add_child(toolbar)
	_add_label(toolbar, "Редактор слов", GOLD, 26)
	_button(toolbar, "Импорт TXT", _pick_file)
	_button(toolbar, "Вставить список", _paste_words)
	_button(toolbar, "Назад", back_requested.emit)
	var hint := _add_label(body, "Одно слово на строку. Нажми на букву, чтобы скрыть её.", Color("#becbdf"))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var manual := HBoxContainer.new()
	body.add_child(manual)
	var word_entry := LineEdit.new()
	word_entry.placeholder_text = "Новое слово"
	word_entry.size_flags_horizontal = SIZE_EXPAND_FILL
	manual.add_child(word_entry)
	word_entry.text_submitted.connect(func(_value): _add_word(word_entry))
	_button(manual, "Добавить", _add_word.bind(word_entry))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(scroll)
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 2)
	_table.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_table)
	var footer := HFlowContainer.new()
	body.add_child(footer)
	_battle = _button(footer, "Проверить в бою", battle_requested.emit)
	_apply_main = _button(footer, "Сделать основным", _confirm_main)
	_apply_main.tooltip_text = "Заменить словарь обычных боёв и меню словаря"
	_status = _add_label(body, "", Color("#becbdf"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rebuild()
	_update_status("Добавь слова вручную или импортируй TXT." if bank.rows.is_empty() else "")


func _rebuild() -> void:
	_clear(_table)
	var header := _row(Color("#222e43"))
	var names := ["Слово", "Правильные буквы", "Неправильные буквы"]
	for index: int in names.size():
		_add_label(_cell(header, index), names[index], GOLD)
	for index: int in bank.rows.size():
		_add_row(bank.rows[index], index)


func _add_row(row: Dictionary, index: int) -> void:
	var line := _row(Color("#192436") if index % 2 == 0 else Color("#1c283b"))
	var word := HFlowContainer.new()
	var word_column := _cell(line, 0)
	word_column.add_child(word)
	_button(word_column, "Удалить слово", _remove_word.bind(row)).tooltip_text = "Удалить из редактируемого списка"
	var correct := HFlowContainer.new()
	_cell(line, 1).add_child(correct)
	var wrong_column := _cell(line, 2)
	var wrong := HFlowContainer.new()
	wrong_column.add_child(wrong)
	var entry_row := HBoxContainer.new()
	wrong_column.add_child(entry_row)
	var entry := LineEdit.new()
	entry.placeholder_text = "Например, а, е"
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry_row.add_child(entry)
	var refresh := _fill_cells.bind(row, word, correct, wrong)
	entry.text_submitted.connect(func(_value): _add_wrong(row, entry, refresh))
	_button(entry_row, "+", _add_wrong.bind(row, entry, refresh)).tooltip_text = "Добавить неправильные буквы"
	refresh.call()


func _fill_cells(row: Dictionary, word: HFlowContainer, correct: HFlowContainer, wrong: HFlowContainer) -> void:
	_clear(word)
	_clear(correct)
	_clear(wrong)
	var full: String = row["word"]
	for slot: int in full.length():
		var letter := full[slot].to_upper()
		var hidden: bool = row["hidden"].has(slot)
		var change := _toggle_slot.bind(row, slot, word, correct, wrong)
		var tile := _button(word, "_" if hidden else letter, change)
		tile.tooltip_text = ("Вернуть " if hidden else "Скрыть ") + letter
		tile.custom_minimum_size.x = 28
		if hidden:
			_button(correct, letter + " ×", change, GOLD).tooltip_text = "Вернуть букву на позицию %d" % (slot + 1)
	for letter: String in row["wrong"]:
		_button(wrong, letter.to_upper() + " ×", func():
			row["wrong"].erase(letter)
			row.erase("original")
			_fill_cells(row, word, correct, wrong)
			_save()
		)
	if row["hidden"].is_empty():
		_add_label(correct, "—")
	if full.length() > Bank.MAX_WORD_LENGTH:
		_add_label(word, "Для боя — до %d букв" % Bank.MAX_WORD_LENGTH, GOLD, 12)


func _toggle_slot(row: Dictionary, slot: int, word: HFlowContainer, correct: HFlowContainer, wrong: HFlowContainer) -> void:
	var original: Variant = row.get("original")
	row.erase("original")
	if row["hidden"].has(slot):
		row["hidden"].erase(slot)
	else:
		row["hidden"].append(slot)
		var task := bank.question(row)
		if task["options"].size() > Bank.MAX_OPTIONS:
			row["hidden"].erase(slot)
			_update_status("В боевой строке помещается до %d вариантов." % Bank.MAX_OPTIONS)
			if original != null:
				row["original"] = original
			return
		row["wrong"].erase(row["word"][slot])
	_fill_cells(row, word, correct, wrong)
	word.get_child(slot).grab_focus()
	_save()


func _add_wrong(row: Dictionary, entry: LineEdit, refresh: Callable) -> void:
	var text := entry.text.to_lower().replace(",", "").replace(" ", "")
	if text.is_empty():
		return
	var task := bank.question(row)
	var additions: Array[String] = []
	for letter: String in text:
		if not (Bank.ALPHABET + "_").contains(letter):
			_update_status("Введи русские буквы. Разделить их можно запятыми.")
			return
		if task["answers"].has(letter):
			_update_status("«%s» уже отмечена как правильная буква." % letter)
			return
		if not row["wrong"].has(letter) and not additions.has(letter):
			additions.append(letter)
	if task["options"].size() + additions.size() > Bank.MAX_OPTIONS:
		_update_status("В боевой строке помещается до %d вариантов." % Bank.MAX_OPTIONS)
		return
	row.erase("original")
	row["wrong"].append_array(additions)
	entry.clear()
	refresh.call()
	_save()


func _add_word(entry: LineEdit) -> void:
	_import(entry.text)
	entry.clear()


func _import(text: String) -> void:
	var before := bank.rows.size()
	var count := bank.import_text(text)
	for index: int in range(before, bank.rows.size()):
		_add_row(bank.rows[index], index)
	_save("Добавлено — %d. Повторы и некорректные строки — %d." % [count.x, count.y])


func _save(message := "") -> void:
	var result := bank.save()
	_update_status(message if result == OK else "Не удалось записать словарь. Изменения пока в памяти.")


func _update_status(message: String) -> void:
	var ready := bank.ready_questions().size()
	_battle.disabled = ready == 0
	_apply_main.disabled = ready == 0 or ready != bank.rows.size()
	var counts := "Слов — %d · готово к бою — %d" % [bank.rows.size(), ready]
	if ready < bank.rows.size():
		counts += "\nДля основного словаря настрой пропуски и варианты во всех строках."
	_status.text = counts if message.is_empty() else counts + "\n" + message


func _remove_word(row: Dictionary) -> void:
	bank.rows.erase(row)
	_rebuild()
	_save()


func _confirm_main() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Заменить основной словарь?"
	dialog.dialog_text = "Обычные бои и меню «Словарь» будут использовать этот список."
	dialog.ok_button_text = "Сделать основным"
	dialog.confirmed.connect(func():
		var result := bank.save_as_main()
		_update_status("Основной словарь сохранён." if result == OK else "Не удалось сохранить основной словарь.")
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _paste_words() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Вставить список слов"
	dialog.ok_button_text = "Добавить слова"
	var text := TextEdit.new()
	text.placeholder_text = "Вставь по одному слову на строку"
	text.custom_minimum_size = Vector2(420, 230)
	dialog.add_child(text)
	dialog.confirmed.connect(func():
		_import(text.text)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	text.grab_focus()


func _pick_file() -> void:
	if OS.has_feature("web"):
		_web_callback = JavaScriptBridge.create_callback(_receive_file)
		var web_window := JavaScriptBridge.get_interface("window")
		web_window.letterKnightReadWords = _web_callback
		JavaScriptBridge.eval("""
			(() => {
				const report = window.letterKnightReadWords;
				delete window.letterKnightReadWords;
				const input = document.createElement('input');
				input.type = 'file';
				input.accept = '.txt,text/plain';
				input.hidden = true;
				document.body.append(input);
				input.oncancel = () => input.remove();
				input.onchange = async () => {
					const file = input.files[0];
					input.remove();
					if (!file) return;
					try { report(await file.text(), false); }
					catch (_) { report('', true); }
				};
				input.click();
			})();
		""", true)
		return
	if not is_instance_valid(_dialog):
		_dialog = FileDialog.new()
		_dialog.title = "Открыть список слов"
		_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_dialog.add_filter("*.txt", "Текстовые файлы")
		_dialog.file_selected.connect(_read_file)
		add_child(_dialog)
	_dialog.popup_centered_ratio(.8)


func _receive_file(args: Array) -> void:
	if args.size() < 2 or args[1]:
		_update_status("Не удалось прочитать TXT.")
	else:
		_import(String(args[0]))


func _read_file(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_update_status("Не удалось прочитать TXT.")
		return
	_import(file.get_as_text())


func _row(color: Color) -> HBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.content_margin_left = 10
	style.content_margin_right = 10
	panel.add_theme_stylebox_override("panel", style)
	_table.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	panel.add_child(line)
	return line


func _cell(line: HBoxContainer, index: int) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.custom_minimum_size.x = WIDTHS[index]
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	cell.size_flags_stretch_ratio = WIDTHS[index]
	line.add_child(cell)
	return cell


func _button(parent: Control, caption: String, action: Callable, color := Color("#f0ede3")) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 31
	button.add_theme_color_override("font_color", color)
	parent.add_child(button)
	button.pressed.connect(action, CONNECT_DEFERRED)
	return button


func _add_label(parent: Control, caption: String, color := Color("#f0ede3"), font_size := 15) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _make_theme() -> Theme:
	var editor_theme := Theme.new()
	for state: String in ["normal", "hover", "pressed"]:
		var button := StyleBoxFlat.new()
		button.bg_color = Color("#26354d") if state == "normal" else Color("#374963")
		button.border_color = Color("#506583") if state == "normal" else GOLD
		button.set_border_width_all(1)
		button.set_corner_radius_all(4)
		button.content_margin_left = 8
		button.content_margin_right = 8
		editor_theme.set_stylebox(state, "Button", button)
	return editor_theme
