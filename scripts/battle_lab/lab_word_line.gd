extends RichTextLabel

const PAPER := Color("#ece6d8")


func _init() -> void:
	bbcode_enabled = true
	custom_minimum_size.y = 44
	scroll_active = false
	autowrap_mode = TextServer.AUTOWRAP_OFF
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func display(value: String, tint: Color) -> void:
	add_theme_color_override("default_color", tint)
	text = "[center]%s[/center]" % value


func restore_word(task: Dictionary) -> void:
	var word: String = task["fullWord"]
	var mask: String = task["word"]
	var index := mask.find("_")
	if index < 0:
		display(word, PAPER)
		return
	add_theme_color_override("default_color", PAPER)
	text = ("[center]%s[bgcolor=#594321][color=#ffd487][pulse freq=2.5 color=#fff5cd]%s[/pulse][/color][/bgcolor]%s[/center]"
		% [word.left(index), word.substr(index, 1), word.substr(index + 1)])
