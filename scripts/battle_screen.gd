extends Control

const Rules := preload("res://scripts/battle_rules.gd")
const Arena := preload("res://scripts/arena.gd")
const GOLD := Color("#f5c376")
const INK := Color("#bec7dc")
const DANGER := Color("#f1989e")
const SFX := {
	"select": preload("res://assets/sfx/select.wav"),
	"gold": preload("res://assets/sfx/gold.wav"),
	"ink": preload("res://assets/sfx/ink.wav"),
	"web": preload("res://assets/sfx/web.wav"),
	"spell": preload("res://assets/sfx/spell.wav"),
	"ember": preload("res://assets/sfx/ember.wav"),
	"victory": preload("res://assets/sfx/victory.wav"),
}

@onready var arena: Arena = $Stage/Arena
@onready var audio: AudioStreamPlayer = $Audio
@onready var word: HBoxContainer = %Word
@onready var choices: HFlowContainer = %Choices
@onready var confirmation: Button = %Action
@onready var undo: Button = %Undo
@onready var feedback: Label = %Feedback
@onready var sound: Button = %Sound
@onready var encounter_menu: HFlowContainer = %Encounters

var rules: Rules = Rules.new()
var encounters: Array = []
var dictionary: Dictionary = {}
var current_index := 0
var game_width := 480
var hero_vital: Dictionary
var enemy_vital: Dictionary


func _ready() -> void:
	theme = _game_theme()
	_style_gold_button(confirmation)
	%Place.add_theme_color_override("font_color", Color("#f0dfc0"))
	%Place.add_theme_font_size_override("font_size", 21)
	%ArenaFrame.add_theme_stylebox_override("panel", _box(Color("#080a12"), Color("#536483"), 2, 2))
	%BattleView.texture = $Stage.get_texture()
	hero_vital = _make_vital(%HeroBox, "Рыцарь", Color("#6ea3fa"))
	enemy_vital = _make_vital(%EnemyBox, "Кляксёныш", Color("#ac65f1"))
	encounters = JSON.parse_string(FileAccess.get_file_as_string("res://data/encounters.json")) as Array
	dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/words.json")) as Dictionary
	for index: int in encounters.size():
		var definition: Dictionary = encounters[index]
		var button := Button.new()
		button.custom_minimum_size.y = 44
		button.text = definition.get("navigationLabel", definition["enemy"])
		button.pressed.connect(_open_encounter.bind(index))
		encounter_menu.add_child(button)
	confirmation.pressed.connect(_act)
	undo.pressed.connect(_erase)
	sound.toggled.connect(_sound_changed)
	arena.impact.connect(_on_impact)
	arena.sequence_finished.connect(_on_sequence_finished)
	get_viewport().size_changed.connect(_reflow)
	_open_encounter(0)
	_reflow()


func _reflow() -> void:
	var viewport := get_viewport_rect().size
	game_width = maxi(230, mini(940, int(viewport.x) - 24))
	var portrait := viewport.x < viewport.y
	if not portrait:
		game_width = mini(game_width, maxi(300, roundi((viewport.y - 306.0) * 16.0 / 9.0)))
	%Game.custom_minimum_size.x = game_width
	var scene_ratio := 1.5 if portrait else 16.0 / 9.0
	%BattleView.custom_minimum_size = Vector2(game_width - 4, roundf((game_width - 4) / scene_ratio))
	%BattleView.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if portrait else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	%Place.add_theme_font_size_override("font_size", 17 if game_width < 450 else 21)
	if not rules.question.is_empty():
		_paint_word()


func _open_encounter(index: int) -> void:
	current_index = index
	var profile: Dictionary = encounters[index]
	audio.stop()
	rules.start(profile, dictionary)
	arena.load_encounter(profile["arena"])
	%Place.text = String(profile["place"]).to_upper()
	enemy_vital["name"].text = profile["enemy"]
	enemy_vital["bar"].max_value = rules.enemy_hp
	var tint := Color("#df5b64") if profile["arena"].get("attack") == "ember" else Color("#ac65f1")
	enemy_vital["bar"].add_theme_stylebox_override("fill", _box(tint, tint, 0, 0))
	for child: Button in encounter_menu.get_children():
		child.disabled = child.get_index() == current_index
	_show_question()


func _show_question() -> void:
	for child: Node in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	for letter: String in rules.question["options"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(44, 44)
		button.add_theme_font_size_override("font_size", 20)
		button.text = letter
		button.pressed.connect(_select.bind(letter))
		choices.add_child(button)
	_message("Вставь пропущенные буквы.")
	_paint()


func _paint() -> void:
	_paint_word()
	for choice: Button in choices.get_children():
		choice.disabled = rules.phase != Rules.Phase.INPUT or rules.ready()
	undo.disabled = rules.phase != Rules.Phase.INPUT or rules.entered.is_empty()
	confirmation.disabled = rules.phase == Rules.Phase.ANIMATION or (rules.phase == Rules.Phase.INPUT and not rules.ready())
	match rules.phase:
		Rules.Phase.RESULT:
			confirmation.text = "Следующее слово"
		Rules.Phase.WON, Rules.Phase.LOST:
			confirmation.text = "Сыграть снова"
		_:
			confirmation.text = "Удар"
	hero_vital["hp"].text = str(rules.hero_hp)
	hero_vital["bar"].value = rules.hero_hp
	enemy_vital["hp"].text = str(rules.enemy_hp)
	enemy_vital["bar"].value = rules.enemy_hp


func _paint_word() -> void:
	for child: Node in word.get_children():
		word.remove_child(child)
		child.queue_free()
	var masked := String(rules.question["word"])
	var max_width := floori((game_width - 24.0 - 4.0 * (masked.length() - 1)) / masked.length())
	var tile_width := clampi(max_width, 15, 44)
	var blank := 0
	for character: String in masked:
		var tile := Label.new()
		tile.custom_minimum_size = Vector2(tile_width, 38)
		tile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tile.add_theme_font_size_override("font_size", mini(22, tile_width - 3))
		var background := Color("#212a40")
		var border := Color("#46536e")
		var text_color := Color("#eee5da")
		if character == "_":
			if blank < rules.entered.size():
				character = rules.entered[blank]
				var wrong: bool = not rules.result.is_empty() and character != rules.question["answers"][blank]
				background = Color("#632a46") if wrong else GOLD
				border = DANGER if wrong else Color("#fae2ad")
				text_color = Color("#ffe4e4") if wrong else Color("#281b19")
			else:
				character = "·"
				background = Color("#0e1422")
				border = Color("#66748e")
			blank += 1
		tile.text = character
		tile.add_theme_stylebox_override("normal", _box(background, border, 1, 0))
		tile.add_theme_color_override("font_color", text_color)
		word.add_child(tile)


func _select(letter: String) -> void:
	if rules.enter(letter):
		_cue("select")
		_paint()


func _erase() -> void:
	if rules.erase():
		_paint()


func _act() -> void:
	if rules.phase in [Rules.Phase.WON, Rules.Phase.LOST]:
		rules.restart()
		arena.restart()
		_show_question()
		return
	if rules.next():
		_show_question()
		return
	var result := rules.submit()
	if result.is_empty():
		return
	if result["correct"]:
		_message("Слово оживает!", GOLD)
	else:
		_message(rules.encounter["heavyCounter"] if result["heavy"] else rules.encounter["counter"], DANGER)
	_paint()
	arena.begin(result)


func _on_impact() -> void:
	rules.impact()
	_cue("gold" if rules.result["correct"] else String(rules.encounter["arena"].get("attack", "ink")))
	_paint()


func _on_sequence_finished() -> void:
	rules.finish()
	if rules.phase == Rules.Phase.WON:
		_message(rules.encounter["victory"], GOLD)
		_cue("victory")
	elif rules.phase == Rules.Phase.LOST:
		_message("Рыцарь повержен. Верное слово — %s." % rules.result["word"], DANGER)
	elif rules.result["correct"]:
		_message("Попадание!", GOLD)
	else:
		_message("Верное слово — %s." % rules.result["word"], DANGER)
	_paint()


func _message(text: String, color := INK) -> void:
	feedback.text = text
	feedback.add_theme_color_override("font_color", color)


func _sound_changed(enabled: bool) -> void:
	sound.text = "Звук вкл." if enabled else "Звук выкл."
	if enabled:
		_cue("select")
	else:
		audio.stop()


func _cue(name: String) -> void:
	if sound.button_pressed:
		audio.stream = SFX[name]
		audio.play()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_act()
	elif event.keycode == KEY_BACKSPACE:
		_erase()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_6:
		var index: int = event.keycode - KEY_1
		if index < rules.question["options"].size():
			_select(rules.question["options"][index])
	elif event.unicode != 0:
		_select(String.chr(event.unicode).to_upper())
	else:
		return
	get_viewport().set_input_as_handled()


func _make_vital(parent: VBoxContainer, title: String, tint: Color) -> Dictionary:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _box(Color("#0b0e1bee"), Color("#71819e"), 1, 5))
	parent.add_child(panel)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(row)
	var caption := Label.new()
	caption.text = title
	caption.add_theme_font_size_override("font_size", 13)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var hp := Label.new()
	hp.add_theme_font_size_override("font_size", 13)
	row.add_child(hp)
	var meter := ProgressBar.new()
	meter.custom_minimum_size = Vector2(103, 5)
	meter.show_percentage = false
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.add_theme_stylebox_override("background", _box(Color("#282337"), Color("#282337"), 0, 0))
	meter.add_theme_stylebox_override("fill", _box(tint, tint, 0, 0))
	stack.add_child(meter)
	return {"name": caption, "hp": hp, "bar": meter}


func _style_gold_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _box(GOLD, Color("#fae2ad"), 1, 9))
	button.add_theme_stylebox_override("hover", _box(Color("#ffdb93"), Color("#fff0c2"), 1, 9))
	button.add_theme_stylebox_override("pressed", _box(Color("#cfa158"), Color("#f6cb82"), 1, 9))
	button.add_theme_stylebox_override("disabled", _box(Color("#66523c"), Color("#9b7c54"), 1, 9))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("#261b17"))


func _game_theme() -> Theme:
	var result := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Noto Sans Mono", "Consolas"])
	result.default_font = font
	result.default_font_size = 15
	result.set_stylebox("panel", "PanelContainer", _box(Color("#151a2a"), Color("#39445f"), 2, 9))
	result.set_stylebox("normal", "Button", _box(Color("#262f47"), Color("#53637f"), 1, 7))
	result.set_stylebox("hover", "Button", _box(Color("#344365"), Color("#8297b9"), 1, 7))
	result.set_stylebox("pressed", "Button", _box(Color("#26304b"), GOLD, 1, 7))
	result.set_stylebox("disabled", "Button", _box(Color("#1b2234"), Color("#3d4965"), 1, 7))
	result.set_stylebox("focus", "Button", _box(Color.TRANSPARENT, GOLD, 2, 7))
	result.set_color("font_color", "Label", Color("#eee7dc"))
	result.set_color("font_color", "Button", Color("#eee7dc"))
	result.set_color("font_disabled_color", "Button", Color("#b1a99c"))
	return result


func _box(fill: Color, edge: Color, width: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style
