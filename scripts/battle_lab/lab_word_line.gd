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


func display_question(mask: String, entered: Array[String]) -> void:
	display(filled_mask(mask, entered, true), PAPER)


func filled_mask(mask: String, entered: Array[String], highlight := false, restored := false) -> String:
	var blank := 0
	var output := ""
	for glyph: String in mask:
		if glyph != "_":
			output += glyph
			continue
		if blank >= entered.size():
			output += "_"
		elif not restored or entered[blank] != "_":
			var letter := entered[blank]
			output += "[bgcolor=#594321][color=#ffd487]%s[/color][/bgcolor]" % letter if highlight else letter
		blank += 1
	return output


func restore_word(task: Dictionary) -> void:
	display(filled_mask(task["word"], task["answers"], true, true), PAPER)
