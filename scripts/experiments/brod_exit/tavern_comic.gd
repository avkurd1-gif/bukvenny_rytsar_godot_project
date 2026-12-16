extends "res://scripts/story/illustrated_comic.gd"

const PAGES: Array[String] = [
	"res://assets/story/tikhiy-brod/tavern-1.webp",
	"res://assets/story/tikhiy-brod/tavern-2.webp",
	"res://assets/story/tikhiy-brod/tavern-3.webp",
]

func _ready() -> void:
	pages = PAGES
	final_action = "Идти к выходу"
	super._ready()
