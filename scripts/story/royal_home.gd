extends Control

const ART := preload("res://assets/story/campaign/knight-menu.webp")
const SHEET := preload("res://scripts/story/royal_menu.png")
var art := TextureRect.new()
var title := TextureRect.new()
var keys := Control.new()

func build(host) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#070d1d")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	art.texture = ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.texture_filter = TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type canvas_item;
uniform float vertical;
void fragment(){
	vec3 night = vec3(.027,.051,.114);
	float l = smoothstep(0.0,.38,UV.x);
	float fade = mix(1.,1.-smoothstep(.68,1.,UV.y),vertical);
	float pulse = .65+.25*sin(TIME*1.35)+.10*sin(TIME*2.7);
	float rim = 1.-smoothstep(.0,.30,length((UV-vec2(.73,.42))*vec2(1.7,1.)));
	vec3 c = texture(TEXTURE, UV).rgb + vec3(.04,.06,.12)*rim*pulse;
	COLOR = vec4(mix(night,c,fade*l),1.);
}
"""
	art.material = mat
	add_child(art)
	var heading := AtlasTexture.new()
	heading.atlas = SHEET
	heading.region = Rect2(0,0,960,360)
	title.texture = heading
	title.texture_filter = TEXTURE_FILTER_LINEAR
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(title)
	add_child(keys)
	var resume := _key("Продолжить",Rect2(16,190,448,72),host._continue)
	resume.disabled = host.checkpoint < 0
	resume.tooltip_text = "Сначала начни сюжет" if resume.disabled else host.CHAPTERS[host.checkpoint]
	_key("Сюжет",Rect2(16,278,216,124),host._new_story)
	_key("Бои на выбор",Rect2(248,278,216,124),host._show_battles)
	_key("Словарь",Rect2(16,418,216,124),host._show_dictionary)
	_key("Статистика",Rect2(248,418,216,124),host._show_stats)
	_key("Режим разработчика",Rect2(76,556,328,62),host._show_developer)
	resized.connect(_arrange)
	_arrange()

func _key(label: String, rect: Rect2, action: Callable) -> Button:
	var key := Button.new()
	key.accessibility_name = label
	key.position = rect.position
	key.size = rect.size
	key.texture_filter = TEXTURE_FILTER_LINEAR
	key.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state: String in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxTexture.new()
		style.texture = SHEET
		style.region_rect = Rect2(rect.position*2,rect.size*2)
		style.set_content_margin_all(0)
		match state:
			"hover": style.modulate_color = Color(1.23,1.18,1.10)
			"pressed": style.modulate_color = Color(.84,.80,.78)
			"disabled": style.modulate_color = Color(.83,.82,.86,.81)
		key.add_theme_stylebox_override(state,style)
	key.pressed.connect(action, CONNECT_DEFERRED)
	keys.add_child(key)
	return key

func _arrange() -> void:
	var w := size.x
	var h := size.y
	var portrait := w < h
	art.material.set_shader_parameter("vertical",float(portrait))
	if portrait:
		var s := minf(w/488.,h*.60/438.)
		var top := h-440*s
		var art_h := minf(top+55*s,w*1.35)
		art.size = Vector2(art_h*1.778,art_h)
		art.position = Vector2(w*.699-art.size.x*.79,maxf(0,(top+55*s-art_h)*.5))
		title.size = Vector2(1,.375)*w*.61
		title.position = Vector2(w*.008,top*.37-title.size.y*.5)
		keys.scale = Vector2.ONE*s
		keys.position = Vector2(w*.5-240*s,top-190*s)
	else:
		var s := minf((h-12)/626.,w*.54/480.)
		art.size = Vector2(clampf(w,h*1.62,h*1.9),h)
		art.position = Vector2(w-art.size.x,0)
		keys.scale = Vector2.ONE*s
		keys.position = Vector2(w*.28-240*s,(h-626*s)*.5)
		title.position = keys.position
		title.size = Vector2(480,180)*s
