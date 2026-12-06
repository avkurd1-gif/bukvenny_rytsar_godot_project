extends Control

const Art := preload("res://scripts/battle_lab/lab_boss_art.gd")

var stage := 0
var transition := -1.0
var flare := 0.0
var defeat := 0.0
var clock := 0.0
var attack_age := INF
var _art := Art.new()


func _draw() -> void:
	_art.stage = stage
	_art.draw_actor(self, Vector2(128, 172), 159.0, transition, flare, defeat, clock, attack_age)
