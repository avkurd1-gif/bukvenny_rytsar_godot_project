extends RefCounted

const OPENING := {"pitch": 15.0, "yaw": 0.0, "distance": 16.0, "fov": 42.0, "height": 1.6}
const CAMERA := {"pitch": 34.0, "yaw": 0.0, "distance": 16.0, "fov": 45.0, "height": 1.7}
const LIVING_FOV := 48.0
const IMAGE := {
	"dof": true, "auto_focus": true, "dof_strength": 100.0, "focus_width": .75,
	"near_blur": 120.0, "far_blur": 115.0, "focus_falloff": 2.25, "focus_tilt": 10.0,
	"fog": 80.0, "bloom": 55.0, "brightness": 108.0, "contrast": 108.0,
	"saturation": 108.0, "ao": 85.0, "cold": 100.0, "warm": 100.0,
	"reflections": 100.0, "shadows": 1, "render_scale": 100.0, "quality": 1
}
const LIVING_IMAGE := {
	"dof_strength": 125.0, "focus_width": .5, "near_blur": 165.0, "far_blur": 145.0,
	"focus_falloff": 2.5, "focus_tilt": 8.0, "fog": 90.0, "bloom": 72.0,
	"brightness": 111.0, "contrast": 113.0, "saturation": 104.0, "ao": 100.0,
	"cold": 94.0, "warm": 125.0, "reflections": 125.0
}
const IMAGE_SLIDERS := [
	["dof_strength", "Сила диорамного эффекта", "%d%%", Vector3(0, 160, 5)],
	["focus_width", "Запас зоны резкости", "%.1f м", Vector3(0, 6, .25)],
	["near_blur", "Размытие переднего плана", "%d%%", Vector3(0, 180, 5)],
	["far_blur", "Размытие дальнего плана", "%d%%", Vector3(0, 180, 5)],
	["focus_falloff", "Плавность размытия", "%.1f м", Vector3(1, 10, .25)],
	["focus_tilt", "Наклон фокуса", "%.0f°", Vector3(-35, 35, 1)],
	["bloom", "Свечение", "%d%%", Vector3(0, 140, 5)],
	["brightness", "Экспозиция", "%d%%", Vector3(55, 155, 1)],
	["contrast", "Контраст", "%d%%", Vector3(70, 145, 1)],
	["saturation", "Насыщенность", "%d%%", Vector3(0, 160, 1)],
	["ao", "Контактное затенение", "%d%%", Vector3(0, 150, 5)],
	["fog", "Плотность тумана", "%d%%", Vector3(0, 180, 5)],
	["cold", "Холодное освещение", "%d%%", Vector3(0, 150, 5)],
	["warm", "Тёплое освещение", "%d%%", Vector3(0, 150, 5)],
	["reflections", "Сила отражений", "%d%%", Vector3(0, 150, 5)],
	["render_scale", "Масштаб рендера", "%d%%", Vector3(50, 125, 5)]
]


static func defaults() -> Dictionary:
	return CAMERA.merged(IMAGE)


static func arrival(progress: float, destination: Dictionary) -> Dictionary:
	var blend := smoothstep(0.0, 1.0, progress)
	var pose := destination.duplicate()
	for key: String in OPENING:
		pose[key] = lerpf(OPENING[key], destination[key], blend)
	return pose
