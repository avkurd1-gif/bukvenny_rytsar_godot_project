extends "res://scripts/battle_lab/slovozhor_hud.gd"

signal camera_requested


func build() -> void:
	super.build()
	var camera_button := _button("Камера", 15)
	_place(camera_button, Rect2(243, 10, 87, 45))
	camera_button.pressed.connect(camera_requested.emit)
	_phase.position = Vector2(335, 2)
	_phase.size = Vector2(306, 27)
	_phase.add_theme_font_size_override("font_size", 18)
	_progress.position.x = 335
	_progress.position.y = 31
	_progress.size.x = 306


func refresh_boss(health: int, maximum: int, boss_hp: int, boss_maximum: int, phase: int,
		progress: int, goal: int, phase_name: String) -> void:
	super.refresh_boss(health, maximum, boss_hp, boss_maximum, phase, progress, goal, phase_name)
	_phase.text = "КАМЕННАЯ ПЛИТА"
	var stage: String = ["I", "II", "III"][phase]
	_progress.text = "%s · %s  %d / %d" % [stage, "Слова" if phase == 0 else phase_name, progress, goal]
