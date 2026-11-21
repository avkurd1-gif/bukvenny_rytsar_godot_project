extends Node
## Настройки сюжетного боя. При открытии боя с карты используются обычные настройки.

const ENEMY_NODES := {
	"klaksyonok": "Klaksyonok",
	"klaksa": "Klaksa",
	"spider": "Spider",
	"wizard": "Wizard",
	"slovoed": "Slovoed",
}
const ENEMY_TITLES := {
	"klaksyonok": "Кляксёныш",
	"klaksa": "Клякса",
	"spider": "Чернилоплёт",
	"wizard": "Путаник",
	"slovoed": "Словожор",
}

@export var enable_three_klaksyonok_waves := true
@export_range(1, 10, 1) var klaksyonok_waves_total := 3


func select_enemy(layer: Node) -> Node:
	var selected: String = ENEMY_NODES[StoryFlow.get_current_enemy_id()]
	for node_name: String in ENEMY_NODES.values():
		var character := layer.get_node_or_null(node_name) as CanvasItem
		if character != null:
			character.visible = node_name == selected
	return layer.get_node_or_null(selected)


func wave_count() -> int:
	if enable_three_klaksyonok_waves and StoryFlow.get_current_enemy_id() == "klaksyonok":
		return klaksyonok_waves_total
	return 1


func enemy_title() -> String:
	return ENEMY_TITLES[StoryFlow.get_current_enemy_id()]
