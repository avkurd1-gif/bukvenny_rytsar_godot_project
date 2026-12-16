extends SceneTree

const Lab := preload("res://scripts/battle_lab/battle_lab.gd")
const Duel := preload("res://scripts/experiments/brod_exit/exit_duel.gd")
const Arena := preload("res://scripts/experiments/brod_exit/exit_arena.gd")
const SCENE := preload("res://scenes/experiments/BattleLab.tscn")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var lab := SCENE.instantiate() as Lab
	root.add_child(lab)
	lab._start_exit_duel()
	var duel := lab.inkling as Duel
	var arena := duel.arena as Arena
	var options := duel._camera_lab
	options._apply(options.values.merged({"pitch": 26.0, "yaw": 21.0}, true))
	duel.restart()
	var tween := duel._arrival
	tween.pause()
	var rest := arena.knight.position
	var opening_camera := arena._camera.global_transform
	var opening_reflection := arena.village.reflection_camera.global_transform
	assert(absf(arena._camera.rotation_degrees.x + 15) < .02)
	assert(is_zero_approx(arena._camera.rotation_degrees.y))
	assert(arena._project(rest, 0.0).y < Arena.VIEW_SIZE.y * .96)
	assert(arena._camera.projection == Camera3D.PROJECTION_PERSPECTIVE)
	assert(arena._project(arena._enemy_feet(), .75).y < arena._project(rest, .9).y)
	tween.custom_step(3.95)
	assert(arena.opening_attack < 0 and not duel.hud.visible and not arena.active)
	tween.custom_step(.11)
	assert(arena.opening_attack > 0 and arena._camera.global_transform == opening_camera)
	tween.custom_step(1.70)
	assert(arena.opening_attack < 0 and not arena.active and not duel.hud.visible)
	tween.custom_step(1.2)
	var mid_pitch := -arena._camera.rotation_degrees.x
	assert(mid_pitch > 15.0 and mid_pitch < 34.0 and is_zero_approx(arena._camera.rotation_degrees.y))
	tween.custom_step(2.0)
	assert(duel.state == Duel.State.WORD and duel.health == 100)
	assert(absf(arena._camera.rotation_degrees.x + 34) < .02 and absf(arena._camera.fov - 42) < .02)
	assert(is_zero_approx(arena._camera.rotation_degrees.y))
	assert(arena._camera.global_transform != opening_camera)
	assert(arena.village.reflection_camera.global_transform != opening_reflection)
	assert(arena.knight.position == rest and arena.bullets.is_empty() and arena.cues.is_empty())

	arena.village.hero.facing = 3
	arena.walk = Vector2.RIGHT
	duel.answer("!")
	assert(arena.village.hero.facing == 3 and duel.state == Duel.State.WORD)
	for option: String in duel.question["options"]:
		if option != duel.question["answers"][0]:
			duel.answer(option)
			break
	assert(duel.state == Duel.State.REVEAL and duel.mistakes == 1)
	assert(arena.village.hero.facing == 2 and arena.walk == Vector2.ZERO)
	duel._physics_process(1.3)
	assert(duel.state == Duel.State.DODGE)
	arena.step_wave(.1, Vector2.RIGHT)
	arena._process(0.0)
	assert(arena.village.hero.facing == 3 and arena.knight.position.x > rest.x)
	duel._show_next_word()
	duel.answer(duel.question["answers"][0])
	assert(duel.state == Duel.State.SHOT and duel.correct == 1)
	assert(arena.village.hero.facing == 2)

	options._apply(options.values.merged({"rays": false, "reflections": 0.0, "corruption": false}, true))
	assert(not arena.village.atmosphere.get_shader_parameter("rays"))
	assert(arena.village.reflection_view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	assert(not arena._corruption.visible)
	options._reset()
	assert(arena.village.atmosphere.get_shader_parameter("rays") and arena._corruption.visible)
	print("PASS: Brod exit opening, both answers, dodge, and visual switches")
	quit()
