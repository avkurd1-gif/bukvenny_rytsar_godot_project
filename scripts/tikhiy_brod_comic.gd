extends Control

const PAGES_PATH := "res://data/tikhiy_brod_comic.json"
const VILLAGE := preload("res://video/village_BG2.ogv")
const FOREST := preload("res://video/forest_BG.ogv")

var chapter: GameState.BrodCheckpoint
var pages: Array
var page := 0
var leaving := false

@onready var backdrop: VideoStreamPlayer = $Backdrop
@onready var illustration: TextureRect = $Illustration
@onready var knight: TextureRect = $Knight
@onready var first_enemy: TextureRect = $FirstEnemy
@onready var trio: Control = $Trio
@onready var sign_text: Label = $Sign
@onready var crest: Label = $Crest
@onready var gold: TextureRect = $Gold
@onready var title: Label = $Caption/Stack/Title
@onready var narrative: RichTextLabel = $Caption/Stack/Narrative
@onready var next: Button = $Caption/Stack/Actions/Next


func _ready() -> void:
	chapter = GameState.get_brod_checkpoint()
	var entry := "intro"
	match chapter:
		GameState.BrodCheckpoint.TAVERN_COMIC:
			entry = "tavern"
		GameState.BrodCheckpoint.DEPARTURE:
			entry = "departure"
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PAGES_PATH))
	pages = content[entry]
	next.pressed.connect(_advance)
	_show_page()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER]:
			get_viewport().set_input_as_handled()
			_advance()


func _show_page() -> void:
	var frame: Dictionary = pages[page]
	var stream: VideoStream
	match frame.get("backdrop", ""):
		"village":
			stream = VILLAGE
		"forest":
			stream = FOREST
	if backdrop.stream != stream:
		backdrop.stream = stream
		if stream != null:
			backdrop.play()
	backdrop.visible = stream != null

	var art: String = frame.get("art", "")
	knight.visible = art in ["knight", "encounter", "gold", "three"]
	first_enemy.visible = art == "encounter"
	trio.visible = art == "three"
	crest.visible = art == "crest"
	gold.visible = art == "gold"
	var illustration_path: String = frame.get("illustration", "")
	illustration.texture = load(illustration_path) as Texture2D if not illustration_path.is_empty() else null
	illustration.visible = illustration.texture != null
	sign_text.text = frame.get("sign", "")
	sign_text.modulate = Color("#f6d28c") if art == "gold" else Color("#d6c6a7")
	title.text = frame["title"]
	narrative.text = frame["text"]
	next.text = "Далее"
	if page == pages.size() - 1:
		match chapter:
			GameState.BrodCheckpoint.TAVERN_COMIC:
				next.text = "Начать бой"
			GameState.BrodCheckpoint.DEPARTURE:
				next.text = "На карту"
			_:
				next.text = "Войти в деревню"


func _advance() -> void:
	if leaving:
		return
	page += 1
	if page < pages.size():
		_show_page()
		return

	leaving = true
	match chapter:
		GameState.BrodCheckpoint.TAVERN_COMIC:
			GameState.save_brod_checkpoint(GameState.BrodCheckpoint.BATTLE)
		GameState.BrodCheckpoint.DEPARTURE:
			GameState.save_brod_checkpoint(GameState.BrodCheckpoint.COMPLETE)
		_:
			GameState.save_brod_checkpoint(GameState.BrodCheckpoint.ENTRANCE)
	GameState.open_tikhiy_brod()
