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
	var sky := skyline.material_override as ShaderMaterial
	_check(Miniature.PAINTING.get_size() == Vector2(1774, 887), "Wrong painting size")
	_check(not (lake.get_node("Shore") as Node3D).visible, "Procedural banks still visible")
	_check(sky != lake.water and sky.get_shader_parameter("sky_pass") == true, "Missing painted sky")
	_check(lake.water.get_shader_parameter("sky_pass") != true, "Water no longer follows the plane")
	for surface: ShaderMaterial in [lake.water, sky]:
		_check(surface.get_shader_parameter("painted_lake") == true, "Missing painted backdrop")
		_check(surface.get_shader_parameter("lake_paint") == Miniature.PAINTING, "Wrong backdrop")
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
			_check(absf(camera.rotation_degrees.x + 22.0) < .01, "Opening pitch changed")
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
	var classic := SCENE.instantiate() as Duel
	root.add_child(classic)
	var old_lake := (classic.arena as Arena).lake as Lake
	_check((old_lake.get_node("Shore") as Node3D).visible, "Original shore was hidden")
	_check(old_lake.water.get_shader_parameter("painted_lake") != true, "Painting leaked into classic")
	classic.queue_free()
	print("Black Lake camera failures: ", failures)
	quit(1 if failures else 0)
