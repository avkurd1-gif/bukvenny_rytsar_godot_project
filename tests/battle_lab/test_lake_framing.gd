extends SceneTree
## godot --headless --path . --script res://tests/battle_lab/test_lake_framing.gd

const SCENE := preload("res://scenes/experiments/KlyaksaDiorama.tscn")
const Duel := preload("res://scripts/experiments/klyaksa_diorama/diorama_duel.gd")
const Arena := preload("res://scripts/experiments/klyaksa_diorama/diorama_arena.gd")
const Lake := preload("res://scripts/experiments/klyaksa_diorama/lake_world.gd")
const Miniature := preload("res://scripts/experiments/klyaksa_diorama/lake_miniature.gd")
const Profile := preload("res://scripts/experiments/diorama/diorama_profile.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		push_error(subject)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var duel := SCENE.instantiate() as Duel
	duel.miniature = true
	root.add_child(duel)
	duel._arrival.pause()
	var arena := duel.arena as Arena
	var lake := arena.lake as Lake
	var camera := lake.camera
	var moon := lake.get_node("Moon") as DirectionalLight3D
	var world_key := moon.global_basis.z
	var skyline := lake.get_node("Skyline") as MeshInstance3D
	var offset := (Miniature.MOON_ON_SKYLINE - Vector2(.5, .5)) * (skyline.mesh as QuadMesh).size
	# Top of the 58 px disc in the 1024 x 125 skyline strip.
	var disc_top := skyline.to_global(Vector3(offset.x, -offset.y + 29.0 * 6.5 / 125.0, 0.0))
	var feet := lake.to_water(arena.knight.position, arena.bounds)
	var height := camera.get_viewport().get_visible_rect().size.y
	var settings := Profile.defaults().merged(Profile.LAKE_CAMERA, true)
	duel._camera_lab._apply(settings)
	for step in 13:
		duel._apply_arrival_pose(step / 12.0)
		var crest := feet + camera.global_basis.y * (112.0 * lake.knight.pixel_size)
		var top := camera.unproject_position(crest).y
		var waterline := camera.unproject_position(Vector3(0, 0, lake.klyaksa.position.z)).y
		_check(top - waterline > height * .02, "The crest touches the boss at step %d" % step)
		if step == 0:
			_check(camera.unproject_position(disc_top).y > height * 66.0 / 576.0, "Moon under HUD")
		if step == 12:
			var ratio := (camera.unproject_position(feet).y - top) / height
			_check(absf(ratio - .155) < .005, "Knight scale changed")
			_check(absf(camera.rotation_degrees.x + 34.0) < .01, "Battle pitch changed")
	var end_pose := camera.global_transform
	duel._camera_lab._apply(settings.merged({"height": .6, "distance": 25.0, "fov": 51.0}, true))
	var saved := camera.global_transform
	duel._apply_arrival_pose(0.0)
	_check(is_equal_approx(camera.fov, 42.0), "Saved lens leaked into the opening")
	duel._apply_arrival_pose(1.0)
	_check(camera.global_transform.is_equal_approx(saved) and is_equal_approx(camera.fov, 51.0),
			"Saved lens not restored")
	for yaw in [-22.0, 0.0, 22.0]:
		duel._camera_lab._apply(settings.merged({"yaw": yaw}, true))
		_check(moon.global_basis.z.is_equal_approx(world_key), "Camera moved the world light")
		if yaw == 0.0:
			_check(camera.global_transform.is_equal_approx(end_pose), "Default framing changed")
	duel.queue_free()
	print("Black Lake camera failures: ", failures)
	quit(1 if failures else 0)
