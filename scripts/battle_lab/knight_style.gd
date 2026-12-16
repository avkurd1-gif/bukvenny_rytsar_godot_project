extends RefCounted

const SETTINGS := "user://knight_appearance.cfg"
const VARIANTS := {
	"attack.png": "res://assets/battle_lab/fighters/knight/simplified/attack.png",
	"brod_exit_128.png": "res://assets/battle_lab/fighters/knight/simplified/brod_exit_128.png",
	"diorama.png": "res://assets/battle_lab/fighters/knight/simplified/diorama.png",
	"down.png": "res://assets/battle_lab/fighters/knight/simplified/down.png",
	"hit.png": "res://assets/battle_lab/fighters/knight/simplified/hit.png",
	"idle.png": "res://assets/battle_lab/fighters/knight/simplified/idle.png",
	"profile.png": "res://assets/battle_lab/fighters/knight/simplified/profile.png",
	"rear.png": "res://assets/battle_lab/fighters/knight/simplified/rear.png",
	"recover.png": "res://assets/battle_lab/fighters/knight/simplified/recover.png",
	"windup.png": "res://assets/battle_lab/fighters/knight/simplified/windup.png",
}

static var _simplified := false
static var _loaded := false
static var _textures: Dictionary[String, Texture2D] = {}


static func is_simplified() -> bool:
	if not _loaded:
		var config := ConfigFile.new()
		if config.load(SETTINGS) == OK:
			_simplified = config.get_value("appearance", "simplified", false) == true
		_loaded = true
	return _simplified


static func set_simplified(enabled: bool) -> void:
	if not enabled:
		_textures.clear()
	_simplified = enabled
	_loaded = true
	var config := ConfigFile.new()
	config.set_value("appearance", "simplified", enabled)
	if config.save(SETTINGS) != OK:
		push_warning("Не удалось сохранить облик рыцаря.")


static func texture(original: Texture2D) -> Texture2D:
	if not is_simplified():
		return original
	var filename := original.resource_path.get_file()
	if not VARIANTS.has(filename):
		return original
	if not _textures.has(filename):
		_textures[filename] = load(VARIANTS[filename]) as Texture2D
	return _textures.get(filename, original)
