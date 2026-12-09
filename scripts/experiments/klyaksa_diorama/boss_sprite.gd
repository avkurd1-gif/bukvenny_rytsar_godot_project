extends Control

const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")

var flare := 0.0
var defeat := 0.0
var clock := 0.0
var attack_age := INF
var idle_pulse := true


func _draw() -> void:
	Art.draw_actor(self, Vector2(128, 172), 159.0, flare, defeat, clock, attack_age, idle_pulse)
