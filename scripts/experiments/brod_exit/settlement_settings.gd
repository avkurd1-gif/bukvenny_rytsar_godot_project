extends RefCounted

const PREVIOUS_MOON := {"moon_color": Color("#a6beed"), "moon_azimuth": 144.0, "moon_elevation": 32.0}

const DEFAULTS := {
	"moon_color": Color("#f6f7ff"), "moon_azimuth": 152.0, "moon_elevation": 24.0,
	"ambient": 44.0, "rays": true, "ray_light": 100.0,
	"ray_width": 100.0, "ray_density": 100.0, "ray_scatter": 55.0,
	"ground_fog": true, "fog_color": Color("#435b78"), "fog_height": 1.2,
	"fog_speed": 72.0, "fog_reach": 19.0, "wetness": 100.0,
	"glints": 100.0, "distortion": 75.0,
	"lantern_color": Color("#ffad50"), "lantern_range": 9.0, "flicker": 52.0,
	"ink_light": 100.0, "ink_range": 4.8, "ink_attack": 36.0,
	"corruption": true, "corruption_light": 65.0, "corruption_range": 1.25,
	"corruption_pulse": 75.0, "corruption_spores": 55.0, "corruption_patches": 100.0,
	"vignette": 0.0, "brightness": 108.0, "bloom": 32.0,
}
const GROUPS := {
	"Лунный свет": [
		["moon_color", "Цвет луны"],
		["moon_azimuth", "Азимут", "%.0f°", Vector3(-180, 180, 1)],
		["moon_elevation", "Высота источника", "%.0f°", Vector3(12, 72, 1)],
		["ambient", "Рассеянный свет", "%d%%", Vector3(0, 100, 2)],
	],
	"Лунные лучи": [
		["rays", "Лунные лучи"],
		["ray_light", "Сила лучей", "%d%%", Vector3(0, 160, 5)],
		["ray_width", "Ширина лучей", "%d%%", Vector3(35, 175, 5)],
		["ray_density", "Плотность", "%d%%", Vector3(0, 150, 5)],
		["ray_scatter", "Рассеяние", "%d%%", Vector3(0, 100, 5)],
	],
	"Дымка": [
		["ground_fog", "Дымка над землёй"],
		["fog_color", "Цвет тумана"],
		["fog_height", "Высота", "%.1f м", Vector3(.3, 3, .1)],
		["fog_speed", "Скорость", "%d%%", Vector3(0, 150, 5)],
		["fog_reach", "Дальнее затухание", "%.0f м", Vector3(7, 42, 1)],
	],
	"Влажная дорога": [
		["wetness", "Влажность камня", "%d%%", Vector3(0, 150, 5)],
		["glints", "Сила бликов", "%d%%", Vector3(0, 150, 5)],
		["distortion", "Искажение отражений", "%d%%", Vector3(0, 150, 5)],
	],
	"Фонарь": [
		["lantern_color", "Цвет фонаря"],
		["lantern_range", "Радиус фонаря", "%.1f м", Vector3(2, 13, .25)],
		["flicker", "Мерцание", "%d%%", Vector3(0, 120, 5)],
	],
	"Кляксёныш": [
		["ink_light", "Магический свет", "%d%%", Vector3(0, 160, 5)],
		["ink_range", "Радиус света", "%.1f м", Vector3(1, 8, .25)],
		["ink_attack", "Усиление при атаке", "%d%%", Vector3(0, 100, 5)],
	],
	"Скверна": [
		["corruption", "Периферийная скверна"],
		["corruption_light", "Сила прожилок", "%d%%", Vector3(0, 120, 5)],
		["corruption_range", "Радиус отблеска", "%.2f м", Vector3(0, 3, .15)],
		["corruption_pulse", "Скорость пульса", "%d%%", Vector3(0, 150, 5)],
		["corruption_spores", "Количество спор", "%d%%", Vector3(0, 100, 5)],
		["corruption_patches", "Количество очагов", "%d%%", Vector3(0, 100, 20)],
	],
	"Обработка кадра": [
		["vignette", "Виньетка", "%d%%", Vector3(0, 50, 2)],
	],
}
