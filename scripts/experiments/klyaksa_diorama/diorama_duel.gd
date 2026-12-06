extends "res://scripts/battle_lab/klyaksa_duel.gd"

const DioramaHUD := preload("res://scripts/experiments/klyaksa_diorama/diorama_hud.gd")


func _refresh() -> void:
	super._refresh()
	(hud as DioramaHUD).show_boss_health(enemy_hp, boss.max_hp)
