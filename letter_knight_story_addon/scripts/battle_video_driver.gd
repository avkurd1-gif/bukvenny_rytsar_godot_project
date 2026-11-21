extends VideoStreamPlayer
## Навесьте на уже существующий Battle/VideoStreamPlayer.
## Плеер остаётся единственным фоном. Старые изображения не требуются.

@export_enum("auto", "village", "forest", "library", "basement", "ruins")
var preview_arena: String = "auto"

const VIDEO_PATHS := {
	"village": "res://video/village_BG2.ogv",
	"forest": "res://video/forest_BG.ogv",
	"library": "res://video/library_BG.ogv",
	"basement": "res://video/basement_BG.ogv",
	"ruins": "res://video/ruins_BG.ogv",
}

const ENEMY_ARENAS := {
	"klaksyonok": "village",
	"klaksa": "forest",
	"spider": "library",
	"wizard": "basement",
	"slovoed": "ruins",
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	loop = true
	expand = true
	autoplay = false
	# Видео не должно внезапно дублировать музыку и звуки игры.
	volume_db = -80.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var arena: String = preview_arena
	if StoryFlow.is_story_battle():
		var enemy_id: String = StoryFlow.get_current_enemy_id()
		arena = str(ENEMY_ARENAS.get(enemy_id, "village"))

	if arena == "auto":
		# Если бой запущен через F6 без сюжета, оставляем видео из Inspector.
		if stream != null:
			play()
		return

	set_arena(arena)


func set_arena(arena: String) -> void:
	var path: String = str(VIDEO_PATHS.get(arena, ""))
	stop()
	if path.is_empty() or not ResourceLoader.exists(path):
		stream = null
		push_warning("Нет видео для арены '%s': %s. Добавьте соответствующий файл .ogv." % [arena, path])
		return
	var video_resource: Resource = load(path)
	if video_resource is VideoStream:
		stream = video_resource as VideoStream
		play()
	else:
		stream = null
		push_error("Файл существует, но это не VideoStream: " + path)
