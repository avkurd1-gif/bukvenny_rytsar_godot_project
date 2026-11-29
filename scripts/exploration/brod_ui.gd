extends CanvasLayer

@onready var objective: Label = $Interface/Objective/Margin/Stack/Goal
@onready var hint: Label = $Interface/Hint/Margin/Text
@onready var prompt: Label = $Interface/Prompt/Margin/Text
@onready var pause_panel: Control = $Pause
@onready var resume_button: Button = $Pause/Center/Panel/Margin/Buttons/Resume

var hint_timer: Timer


func _ready() -> void:
	hint_timer = Timer.new()
	hint_timer.one_shot = true
	hint_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	hint_timer.timeout.connect(hint.get_parent().get_parent().hide)
	add_child(hint_timer)
	resume_button.pressed.connect(_toggle_pause)
	$Pause/Center/Panel/Margin/Buttons/Map.pressed.connect(_leave_to_map)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_toggle_pause()


func set_objective(text: String) -> void:
	objective.text = text


func show_hint(text: String, seconds := 5.5) -> void:
	hint.text = text
	hint.get_parent().get_parent().show()
	hint_timer.start(seconds)


func set_prompt(text: String) -> void:
	var panel := prompt.get_parent().get_parent() as Control
	panel.visible = not text.is_empty()
	if panel.visible:
		prompt.text = "E   " + text


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_panel.visible = get_tree().paused
	if pause_panel.visible:
		resume_button.grab_focus()


func _leave_to_map() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(GameState.WORLD_MAP)
