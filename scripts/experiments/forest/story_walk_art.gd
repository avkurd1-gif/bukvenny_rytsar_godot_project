extends RefCounted

const FIRE := preload("res://assets/exploration/story_walk/fire.webp")
const MiraFollower := preload("res://scripts/experiments/forest/mira_follow.gd")
const MiraMaterial := preload("res://scripts/experiments/forest/mira_material.gd")
const TREE_CUTOUT := preload("res://scripts/experiments/forest/tree_cutout.gdshader")
const MIRA := preload("res://assets/exploration/story_walk/mira-walk.webp")
# Стандарт стиля: 1 текстель = 0.026 м, как у рыцаря (Sprite3D.pixel_size).
# Кадр 64x64 -> 1.664 м. Рост Миры задаёт сам рисунок (39 px, около 1.0 м).
const MIRA_FRAME_HEIGHT := 1.664
const PEOPLE: Array[Texture2D] = [
	preload("res://assets/exploration/story_walk/merchant.webp"),
	preload("res://assets/exploration/story_walk/laborer.webp"),
	preload("res://assets/exploration/story_walk/reader.webp"),
	preload("res://assets/exploration/story_walk/herbalist.webp"),
	preload("res://assets/exploration/story_walk/baker.webp"),
	preload("res://assets/exploration/story_walk/town-guard.webp"),
	preload("res://assets/exploration/story_walk/courier.webp"),
	preload("res://assets/exploration/story_walk/smith.webp"),
	preload("res://assets/exploration/story_walk/pottery-customer.webp"),
	preload("res://assets/exploration/story_walk/trader.webp"),
	preload("res://assets/exploration/story_walk/scholar.webp"),
]
const STALLS: Array[Texture2D] = [
	preload("res://assets/exploration/story_walk/produce-stall.webp"),
	preload("res://assets/exploration/story_walk/book-stall.webp"),
	preload("res://assets/exploration/story_walk/bread-stall.webp"),
	preload("res://assets/exploration/story_walk/pottery-stall.webp"),
]
const TREES: Array[Texture2D] = [
	preload("res://assets/exploration/story_walk/bare-oak.webp"),
	preload("res://assets/exploration/story_walk/damaged-pine.webp"),
	preload("res://assets/exploration/story_walk/green-oak.webp"),
	preload("res://assets/exploration/story_walk/green-fir.webp"),
	preload("res://assets/exploration/story_walk/gnarled-beech.webp"),
	preload("res://assets/exploration/story_walk/snapped-pine.webp"),
	preload("res://assets/exploration/story_walk/rust-ash.webp"),
	preload("res://assets/exploration/story_walk/silver-birch.webp"),
	preload("res://assets/exploration/story_walk/round-beech.webp"),
	preload("res://assets/exploration/story_walk/scots-pine.webp"),
]
const DARK_TREES := [4, 1, 5, 6, 0]
const GREEN_TREES := [7, 2, 8, 3, 9]
const UNDERGROWTH: Array[Texture2D] = [
	preload("res://assets/exploration/story_walk/brambles.webp"),
	preload("res://assets/exploration/story_walk/ferns.webp"),
	preload("res://assets/exploration/story_walk/trail-grass.webp"),
	preload("res://assets/exploration/story_walk/low-shrubs.webp"),
]


static func sprite(parent: Node3D, at: Vector3, texture: Texture2D, height: float, columns := 1, rows := 1) -> Sprite3D:
	var figure := Sprite3D.new()
	place_sprite(parent, figure, at, texture, height, columns, rows)
	return figure


## with_relief включает освещение по карте рельефа (как у рыцаря). Без него Мира
## освещается обычным способом, как раньше.
static func mira(parent: Node3D, at: Vector3, with_relief := false) -> MiraFollower:
	var figure := MiraFollower.new()
	place_sprite(parent, figure, at, MIRA, MIRA_FRAME_HEIGHT, 5, 3)
	if with_relief:
		figure.material_override = MiraMaterial.make(figure)
		figure.sync_material()
	return figure


static func place_sprite(parent: Node3D, figure: Sprite3D, at: Vector3, texture: Texture2D, height: float, columns: int, rows: int) -> void:
	figure.texture = texture
	figure.hframes = columns
	figure.vframes = rows
	figure.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	figure.pixel_size = height * rows / texture.get_height()
	figure.rotation.y = PI / 2.0
	figure.position = at + Vector3.UP * (height / 2.0)
	figure.shaded = true
	figure.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	figure.alpha_scissor_threshold = .34
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(figure)


static func plant_batch(parent: Node3D, texture: Texture2D, transforms: Array[Transform3D], remove_matte := false) -> void:
	if transforms.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(float(texture.get_width()) / texture.get_height(), 1.0)
	if remove_matte:
		var cutout := ShaderMaterial.new()
		cutout.shader = TREE_CUTOUT
		cutout.set_shader_parameter("tree_atlas", texture)
		cutout.set_shader_parameter("birch", texture == TREES[7])
		quad.material = cutout
	else:
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.roughness = 1.0
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = .34
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		quad.material = material

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = quad
	batch.instance_count = transforms.size()
	for i in range(transforms.size()):
		batch.set_instance_transform(i, transforms[i])
	var plants := MultiMeshInstance3D.new()
	plants.multimesh = batch
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plants)
