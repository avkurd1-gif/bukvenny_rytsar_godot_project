extends Control

signal back_requested

const Logbook := preload("res://scripts/story/study_log.gd")
const Words := preload("res://scripts/battle_lab/lab_words.gd")
const GOLD := Color("#ffd487")
const LIGHT := Color("#fff1d2")
const MUTED := Color("#becbe2")
var panel := PanelContainer.new()
var column := VBoxContainer.new()
var scroll: ScrollContainer
var list: GridContainer
var search: LineEdit
var count: Label
var entries: Array = []
var review: Array = []
var deck := Words.new()
var task: Dictionary
var prompt: Label
var feedback: Label
var options: HBoxContainer
var answered := false
var completed := 0
var score := 0

func build(stats: bool) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/story/campaign/knight-menu.webp")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.self_modulate = Color(.43,.48,.62)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	panel.add_theme_stylebox_override("panel",_box("#0a1124f5","#ad8954",18))
	add_child(panel)
	column.add_theme_constant_override("separation",14)
	panel.add_child(column)
	resized.connect(_fit)
	_fit()
	var source := WordManager.new()
	if source.load_database():
		var seen := {}
		for group: Array in source.database.values():
			for item: Dictionary in group:
				var key := String(item.fullWord).to_lower()
				if not seen.has(key):
					seen[key] = true
					entries.append(item)
	entries.sort_custom(func(a,b): return String(a.fullWord).to_lower().replace("ё","е~") < String(b.fullWord).to_lower().replace("ё","е~"))
	if stats:
		_stats()
	else:
		_dictionary()

func _fit() -> void:
	panel.size = Vector2(minf(size.x-28,906),minf(size.y-28,860))
	panel.position = (size-panel.size)*.5
	if is_instance_valid(list):
		list.columns = 2 if panel.size.x>665 else 1

func _box(fill: String, edge: String, pad: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(edge)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.set_content_margin_all(pad)
	return style

func _label(parent: Control, value: String, pixels:=19, color:=LIGHT) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

func _button(parent: Control, value: String, callback: Callable, primary:=false) -> Button:
	var btn := Button.new()
	btn.text = value
	btn.custom_minimum_size = Vector2(57,52)
	btn.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size",20)
	for state: String in ["normal","pressed","hover","focus"]:
		var fill := "#e6b96f" if primary else "#172849"
		if state!="normal":
			fill = "#ffda8b" if primary else "#2b4270"
		btn.add_theme_stylebox_override(state,_box(fill,"#d1a76b",9))
		btn.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color", Color("#15182b") if primary else LIGHT)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _header(value: String, training:=false) -> void:
	_clear(column)
	list = null
	var bar := HBoxContainer.new()
	column.add_child(bar)
	var heading := _label(bar,value,32,GOLD)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(bar,"  Назад  ",_stats if training else back_requested.emit)
	column.add_child(HSeparator.new())

func _results() -> void:
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	list = GridContainer.new()
	list.columns = 2 if panel.size.x>665 else 1
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation",10)
	list.add_theme_constant_override("v_separation",6)
	scroll.add_child(list)

func _row(item: Dictionary, note: String="") -> void:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel",_box("#131f38","#273656",10))
	list.add_child(cell)
	var line := HBoxContainer.new()
	cell.add_child(line)
	var rich := RichTextLabel.new()
	rich.fit_content = true
	rich.scroll_active = false
	rich.mouse_filter = MOUSE_FILTER_IGNORE
	rich.size_flags_horizontal = SIZE_EXPAND_FILL
	rich.add_theme_font_size_override("normal_font_size",23)
	rich.add_theme_font_size_override("bold_font_size",23)
	line.add_child(rich)
	var blank := 0
	for letter: String in String(item.word).to_lower():
		if letter=="_":
			var answer := String(item.answers[blank]).to_lower()
			blank += 1
			if answer!="_":
				rich.push_color(GOLD)
				rich.push_bold()
				rich.push_underline()
				rich.add_text(answer)
				rich.pop()
				rich.pop()
				rich.pop()
		else:
			rich.add_text(letter)
	if not note.is_empty():
		_label(line,note,16,MUTED)

func _dictionary() -> void:
	_header("Словарь")
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",14)
	column.add_child(bar)
	search = LineEdit.new()
	search.placeholder_text = "Найти слово"
	search.clear_button_enabled = true
	search.custom_minimum_size.y = 54
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	search.add_theme_font_size_override("font_size",21)
	search.add_theme_stylebox_override("normal",_box("#101a30","#637499",12))
	bar.add_child(search)
	count = _label(bar,"",19,GOLD)
	_label(column,"Золотым выделены буквы для тренировки.",17,MUTED)
	_results()
	search.text_changed.connect(_filter)
	_filter("")

func _filter(query: String) -> void:
	_clear(list)
	var needle := query.strip_edges().to_lower().replace("ё","е")
	for item: Dictionary in entries:
		if needle.is_empty() or String(item.fullWord).to_lower().replace("ё","е").contains(needle):
			_row(item)
	count.text = "%d / %d" % [list.get_child_count(),entries.size()]
	if not list.get_child_count():
		_label(list,"Слово не найдено",20,MUTED)
	scroll.scroll_vertical = 0

func _metric(bar: Control, title: String, value: String) -> void:
	var cell := PanelContainer.new()
	cell.add_theme_stylebox_override("panel",_box("#162544","#4e5262",9))
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_child(cell)
	var stack := VBoxContainer.new()
	cell.add_child(stack)
	_label(stack,value,28,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(stack,title,16,MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _stats() -> void:
	_header("Статистика")
	var data := Logbook.load_data()
	var learned := 0
	var right := 0
	var wrong := 0
	review.clear()
	for entry: Dictionary in entries:
		var record: Dictionary = data.words.get(String(entry.fullWord).to_lower(),{})
		var good := int(record.get("right",0))
		right += good
		wrong += int(record.get("wrong",0))
		if record.get("last_wrong",false):
			review.append(entry)
		elif good>0:
			learned += 1
	review.sort_custom(func(a,b): return data.words[String(a.fullWord).to_lower()].wrong > data.words[String(b.fullWord).to_lower()].wrong)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation",10)
	column.add_child(bar)
	_metric(bar,"Слов освоено","%d / %d" % [learned,entries.size()])
	_metric(bar,"Точность","%d%%" % roundi(100.*right/(right+wrong)) if right+wrong>0 else "—")
	var battles := HBoxContainer.new()
	battles.add_theme_constant_override("separation",10)
	column.add_child(battles)
	_metric(battles,"Победы",str(int(data.get("wins",0))))
	_metric(battles,"Поражения",str(int(data.get("losses",0))))
	var info := _label(column,"Верных ответов — %d из %d. Слово освоено, если последний ответ верный." % [right,right+wrong],17,MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(column,"Для повторения   ·   %d" % review.size(),23,GOLD)
	_results()
	for item: Dictionary in review:
		_row(item,"Ошибок  %d" % int(data.words[String(item.fullWord).to_lower()].wrong))
	if review.is_empty():
		var msg := _label(list,"Здесь появятся слова с ошибками." if right+wrong==0 else "Все ошибки исправлены!",18,MUTED)
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.size_flags_horizontal = SIZE_EXPAND_FILL
	else:
		_button(column,"Повторить слова",_practice,true)

func _practice() -> void:
	deck.setup(review)
	completed = 0
	score = 0
	_next()

func _next() -> void:
	if completed == review.size():
		_stats()
		return
	_header("Повторение",true)
	task = deck.next()
	answered = false
	var center := VBoxContainer.new()
	center.size_flags_vertical = SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation",22)
	column.add_child(center)
	_label(center,"Слово %d из %d" % [completed+1,review.size()],20,MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt = _label(center,task.word,34 if task.word.length()<=13 else 25,GOLD)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	options = HBoxContainer.new()
	options.add_theme_constant_override("separation",10)
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(options)
	for letter: String in task.options:
		_button(options,letter,_choose.bind(letter))
	feedback = _label(center,"Выбери пропущенные буквы по порядку",17,MUTED)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _choose(letter: String) -> void:
	if answered:
		return
	if not deck.record(letter,task):
		var partial := ""
		var index := 0
		for c: String in task.word:
			if c=="_" and index < deck.entered.size():
				partial += deck.entered[index] if deck.entered[index]!="_" else "·"
				index += 1
			else:
				partial += c
		prompt.text = partial
		return
	answered = true
	completed += 1
	var correct: bool = deck.entered == task.answers
	score += int(correct)
	Logbook.record(task,correct)
	prompt.text = task.fullWord
	prompt.add_theme_color_override("font_color",Color("#94ecce") if correct else GOLD)
	feedback.text = ("Верно!" if correct else "Запомни правильное написание.")+"   Результат — %d из %d" % [score,completed]
	_clear(options)
	_button(options,"К статистике" if completed==review.size() else "Дальше",_next,true)
