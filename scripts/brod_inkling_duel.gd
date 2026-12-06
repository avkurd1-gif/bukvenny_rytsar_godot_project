extends "res://scripts/battle_lab/inkling_duel.gd"

var _campaign := false


func _ready() -> void:
	_campaign = GameState.get_brod_checkpoint() == GameState.BrodCheckpoint.BATTLE
	super._ready()


func _won() -> void:
	super._won()
	if _campaign:
		GameState.complete_stage(1)
		hud.set_result_action("Продолжить")


func restart() -> void:
	if _campaign and state == State.WON:
		GameState.open_tikhiy_brod()
		return
	super.restart()
