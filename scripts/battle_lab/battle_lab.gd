extends Control

enum Phase { MENU, INTRO, WORD, STRIKE, REVEAL, DEFENSE, HUNT, BETWEEN, VICTORY, DEFEAT, BOSS_SHIFT, BOSS_END, BOSS_INTRO }

const View := preload("res://scripts/battle_lab/lab_view.gd")
const Words := preload("res://scripts/battle_lab/lab_words.gd")
const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const BossStage := preload("res://scripts/battle_lab/lab_boss_stage.gd")
const BossArt := preload("res://scripts/battle_lab/lab_boss_art.gd")
const Intro := preload("res://scripts/battle_lab/lab_duel_intro.gd")
const Inkling := preload("res://scripts/battle_lab/inkling_duel.gd")
const Slovozhor := preload("res://scripts/battle_lab/slovozhor_duel.gd")
const INKLING_DUEL := preload("res://scenes/experiments/InklingDuel.tscn")
const WEBWEAVER_DUEL := preload("res://scenes/experiments/WebweaverDuel.tscn")
const PUTANIK_DUEL := preload("res://scenes/experiments/PutanikDuel.tscn")
const SLOVOZHOR_DUEL := preload("res://scenes/experiments/SlovozhorDuel.tscn")
const DictionarySource := preload("res://scripts/word_manager.gd")
const BALANCE := "res://data/battle_lab/balance.json"
const SFX := {
	"select": preload("res://assets/battle_lab/sfx/select.wav"),
	"gold": preload("res://assets/battle_lab/sfx/gold.wav"),
	"ink": preload("res://assets/battle_lab/sfx/ink.wav"),
	"victory": preload("res://assets/battle_lab/sfx/victory.wav"),
	"warning": preload("res://assets/battle_lab/sfx/lake-warning.wav"),
	"impact": preload("res://assets/battle_lab/sfx/lake-impact.wav"),
	"cleanse": preload("res://assets/battle_lab/sfx/lake-cleanse.wav"),
}
const LAKE_LOOP := preload("res://assets/battle_lab/sfx/lake-loop.wav")

@onready var view: View = $View
@onready var audio: AudioStreamPlayer = $Audio

var config: Dictionary
var words := Words.new()
var boss: Boss
var inkling: Inkling
var slovozhor: Slovozhor
var intro := Intro.new()
var _boss_music: AudioStreamPlayer
var question: Dictionary = {}
var phase := Phase.MENU
var enemy_index := 0
var enemy_hp := 0
var hero_hp := 0
var light := 0
var errors := 0
var control_errors := 0
var blocks := 0
var perfects := 0
var pattern := ""
var _start_hp := 0
var _start_light := 0
var _difficulty: Dictionary
var _force_pattern := ""
var _pattern_index := 0
var _sequential := false
var _hunt_mode := false
var _immortal := false
var _hitboxes := false
var _debug := false
var _power_selected := false
var _powered_strike := false
var _struck := false
var _elapsed := 0.0
var _round_miss := ""
var _boss_arena_config: Dictionary
var _boss_checkpoint: Dictionary
var _last_boss_warning := -1.0
var _last_boss_impact := -1.0


func _ready() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string(BALANCE)) as Dictionary
	config["boss"] = JSON.parse_string(FileAccess.get_file_as_string(Boss.DATA)) as Dictionary
	config["slovozhor"] = JSON.parse_string(FileAccess.get_file_as_string(Slovozhor.DATA)) as Dictionary
	var source := DictionarySource.new()
	if not source.load_database():
		push_error("Battle Lab: не удалось загрузить базу слов.")
	var empty: Array[String] = []
	words.setup(config["words"], source.get_words_for_letters(empty))
	var args := OS.get_cmdline_user_args()
	view.build(config, args.has("--battle-lab-legacy") or args.has("--battle-lab-mode=b"))
	if args.has("--battle-lab-boss=klyaksa"):
		view.select_boss()
	elif args.has("--battle-lab-boss=slovozhor"):
		view.select_slovozhor()
	elif args.has("--battle-lab-mode=b"):
		view.mode_pick.select(1)
	elif args.has("--battle-lab-inkling"):
		view.select_encounter(View.INKLING_INDEX)
	elif args.has("--battle-lab-webweaver"):
		view.select_encounter(View.WEBWEAVER_INDEX)
	elif args.has("--battle-lab-putanik"):
		view.select_encounter(View.PUTANIK_INDEX)
	view.start_requested.connect(start_run)
	view.inkling_requested.connect(start_inkling)
	view.webweaver_requested.connect(start_webweaver)
	view.putanik_requested.connect(start_putanik)
	view.slovozhor_requested.connect(start_slovozhor)
	view.boss_requested.connect(start_boss)
	view.boss_restart_phase_requested.connect(restart_boss_phase)
	view.boss_next_phase_requested.connect(force_next_boss_phase)
	view.answered.connect(answer)
	view.power_changed.connect(_toggle_power)
	view.restart_requested.connect(restart_enemy)
	view.next_requested.connect(next_enemy)
	view.menu_requested.connect(open_menu)
	view.quit_requested.connect(get_tree().quit)
	view.action_requested.connect(_advance_outcome)
	view.arena.hit.connect(_hit)
	view.arena.blocked.connect(_block)
	view.arena.completed.connect(_defense_completed)
	view.arena.volley_warned.connect(view.banner.warn_volley)
	view.arena.volley_fired.connect(view.banner.fire_volley)
	view.arena.volley_warned.connect(_boss_warning)
	view.arena.volley_fired.connect(_boss_attack_sound)
	view.arena.rune_collected.connect(answer)
	add_child(intro)
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.shield_contact.connect(_cue.bind("impact"))
	intro.black_reached.connect(_reveal_boss)
	intro.finished.connect(_unlock_view)
	get_window().size_changed.connect(_fit_window)
	_boss_music = AudioStreamPlayer.new()
	var loop := LAKE_LOOP.duplicate() as AudioStreamWAV
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_boss_music.stream = loop
	_boss_music.volume_db = -15.0
	add_child(_boss_music)
	_fit_window()


func _fit_window() -> void:
	var window := get_window()
	var logical := Vector2i(480, 720) if window.size.x < window.size.y else Vector2i(960, 650)
	var aspect := Window.CONTENT_SCALE_ASPECT_EXPAND
	if boss != null:
		logical = BossStage.VIEW
		if window.size.x >= window.size.y:
			aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	elif is_instance_valid(inkling):
		logical = Inkling.VIEW_SIZE
		aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	elif is_instance_valid(slovozhor):
		logical = Slovozhor.VIEW_SIZE
		aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	if window.content_scale_aspect != aspect:
		window.content_scale_aspect = aspect
	if window.content_scale_size != logical:
		window.content_scale_size = logical


func start_inkling() -> void:
	_open_duel(INKLING_DUEL)


func start_webweaver() -> void:
	_open_duel(WEBWEAVER_DUEL)


func start_putanik() -> void:
	_open_duel(PUTANIK_DUEL)


func start_slovozhor(stage := -1) -> void:
	open_menu()
	view.hide()
	slovozhor = SLOVOZHOR_DUEL.instantiate()
	slovozhor.practice_phase = stage
	slovozhor.immortal = view.immortal_toggle.button_pressed
	slovozhor.lab_requested.connect(open_menu)
	add_child(slovozhor)
	slovozhor.arena.tempo = view.battle_tempo()
	_fit_window()


func _open_duel(scene: PackedScene) -> void:
	open_menu()
	view.hide()
	inkling = scene.instantiate()
	inkling.immortal = view.immortal_toggle.button_pressed
	inkling.lab_requested.connect(open_menu)
	add_child(inkling)
	inkling.arena.tempo = view.battle_tempo()
	_fit_window()


func start_run(index: int, difficulty: int, forced: String, sequential: bool, immortal: bool, hitboxes: bool, debug: bool, mode := 0) -> void:
	open_menu()
	boss = null
	_fit_window()
	_boss_music.stop()
	view.banner.boss_art = null
	view.banner.custom_minimum_size.y = 142
	view.flood_map([])
	_difficulty = config["difficulties"][difficulty]
	_force_pattern = forced
	_sequential = sequential
	_immortal = immortal
	_hitboxes = hitboxes
	_debug = debug
	_hunt_mode = mode == 1
	errors = 0
	control_errors = 0
	blocks = 0
	perfects = 0
	hero_hp = int(config["hero"]["hp"])
	light = 0
	words.reset()
	_begin_enemy(index)


func _begin_enemy(index: int) -> void:
	enemy_index = index
	_start_hp = hero_hp
	_start_light = light
	restart_enemy()


func restart_enemy() -> void:
	if boss != null:
		start_boss(boss.options)
		return
	if phase == Phase.MENU and _difficulty.is_empty():
		return
	view.arena.stop()
	hero_hp = _start_hp
	light = _start_light
	enemy_hp = int(_enemy()["hp"])
	_pattern_index = 0
	pattern = ""
	_round_miss = ""
	_enter(Phase.INTRO)
	view.show_battle(_debug)
	view.word_box.hide()
	view.next.visible = not _sequential and _has_next()
	view.banner.enemy_tint = Color(_enemy()["tint"])
	view.banner.set_animation("notice", 0.0)
	view.transition(0.0)
	view.status.text = "Кляксёныш заметил рыцаря."
	_refresh()


func start_boss(settings: Dictionary) -> void:
	open_menu()
	boss = Boss.new()
	boss.start(config["boss"], settings)
	_boss_arena_config = boss.arena_config(config)
	_difficulty = config["difficulties"][int(settings.get("difficulty", 1))]
	_force_pattern = String(settings.get("pattern", ""))
	_sequential = false
	_hunt_mode = false
	_immortal = bool(settings.get("immortal", false))
	_hitboxes = bool(settings.get("hitboxes", false))
	_debug = bool(settings.get("debug", false))
	hero_hp = int(config["hero"]["hp"])
	light = 0
	errors = 0
	control_errors = 0
	blocks = 0
	perfects = 0
	words.reset()
	view.banner.boss_art = BossArt.new()
	view.banner.boss_art.shake = bool(settings.get("shake", true))
	view.banner.custom_minimum_size.y = 155
	_save_boss_checkpoint()
	if boss.is_stage_test():
		_present_boss_phase()
	else:
		_enter(Phase.BOSS_INTRO)
		_fit_window()
		view.hide()
		view.process_mode = Node.PROCESS_MODE_DISABLED
		intro.play(Intro.Place.LAKE)


func _reveal_boss() -> void:
	_present_boss_phase()
	view.show()


func _unlock_view() -> void:
	view.process_mode = Node.PROCESS_MODE_INHERIT


func _save_boss_checkpoint() -> void:
	_boss_checkpoint = {"hp": hero_hp, "light": light, "errors": errors, "hits": control_errors,
		"perfects": perfects, "deck": words.deck.duplicate(),
		"reviews": words.reviews.duplicate(true), "shown": words.shown}


func restart_boss_phase() -> void:
	if boss == null or phase == Phase.MENU or intro.visible:
		return
	boss.restart_stage()
	hero_hp = _boss_checkpoint["hp"]
	light = _boss_checkpoint["light"]
	errors = _boss_checkpoint["errors"]
	control_errors = _boss_checkpoint["hits"]
	perfects = _boss_checkpoint["perfects"]
	words.deck = _boss_checkpoint["deck"].duplicate()
	words.reviews = _boss_checkpoint["reviews"].duplicate(true)
	words.shown = _boss_checkpoint["shown"]
	_present_boss_phase()


func force_next_boss_phase() -> void:
	if _debug and not intro.visible and phase not in [Phase.MENU, Phase.BOSS_END, Phase.VICTORY, Phase.DEFEAT] and hero_hp > 0:
		_next_boss_phase()


func _next_boss_phase() -> void:
	if boss == null or boss.stage >= config["boss"]["phases"].size() - 1:
		return
	boss.enter_stage(boss.stage + 1)
	_save_boss_checkpoint()
	_present_boss_phase(true)


func _present_boss_phase(keep_position := false) -> void:
	var standing := view.arena.knight.position
	view.arena.stop()
	_fit_window()
	enemy_hp = boss.phase_hp(boss.stage)
	pattern = ""
	_round_miss = ""
	view.show_battle(_debug, true)
	if keep_position:
		view.arena.knight.position = standing
	view.boss_next_phase.disabled = boss.stage == 2
	view.banner.boss_art.stage = boss.stage
	view.banner.boss_art.tentacles = boss.tentacles
	view.banner.set_animation("phase_in", 0.0)
	if DisplayServer.get_name() != "headless":
		_boss_music.pitch_scale = [0.98, 1.02, 1.10][boss.stage]
		if not _boss_music.playing:
			_boss_music.play()
	view.boss_message([
		"Клякса поднимается из Чёрного озера.",
		"Клякса уходит под воду. Чернила подступают к арене.",
		"Чернила отступают. Открыто ядро Кляксы.",
	][boss.stage])
	_enter(Phase.BOSS_SHIFT)
	_cue("gold" if boss.stage == 2 else "ink")
	_refresh()


func next_enemy() -> void:
	if phase == Phase.MENU or not _has_next() or (_sequential and phase != Phase.VICTORY):
		return
	_force_pattern = ""
	if not _sequential:
		hero_hp = int(config["hero"]["hp"])
		light = 0
	_begin_enemy(enemy_index + 1)


func open_menu() -> void:
	intro.cancel()
	_unlock_view()
	if is_instance_valid(inkling):
		remove_child(inkling)
		inkling.queue_free()
		inkling = null
	if is_instance_valid(slovozhor):
		remove_child(slovozhor)
		slovozhor.queue_free()
		slovozhor = null
	view.arena.stop()
	audio.stop()
	_boss_music.stop()
	_enter(Phase.MENU)
	boss = null
	_fit_window()
	view.show_menu()
	view.show()


func _show_word() -> void:
	question = words.next()
	_power_selected = false
	_round_miss = ""
	view.banner.set_animation("", 0.0)
	if _hunt_mode:
		_begin_arena(question["options"])
	else:
		_enter(Phase.WORD)
		view.question(question, light, int(config["light"]["powered_cost"]))
	if boss != null:
		boss.stats["questions"] += 1
		_show_flood_map()
	_refresh()


func _toggle_power(enabled: bool) -> void:
	_power_selected = enabled


func answer(letter: String) -> void:
	if phase not in [Phase.WORD, Phase.HUNT] or not question["options"].has(letter):
		return
	_cue("select")
	var correct: bool = letter == question["answers"][0]
	if correct:
		var cost := int(config["light"]["powered_cost"])
		_powered_strike = _power_selected and light >= cost
		if _powered_strike:
			light -= cost
		_gain(int(config["light"]["correct_gain"]))
		_struck = false
		_enter(Phase.STRIKE)
		view.banner.set_animation("strike", 0.0, _powered_strike)
	else:
		errors += 1
		_round_miss = question["fullWord"]
		words.remember(question)
		_powered_strike = false
		_enter(Phase.REVEAL)
	view.reveal(question, correct, _powered_strike)
	if boss != null:
		boss.record_answer(question["fullWord"], correct, _powered_strike)
	_refresh()


func _begin_arena(letters: Array = []) -> void:
	var definition: Dictionary
	var arena_config := config
	var duration: float
	if boss != null:
		_last_boss_warning = -1.0
		_last_boss_impact = -1.0
		pattern = boss.next_pattern(_force_pattern)
		definition = boss.prepare_attack(pattern)
		arena_config = _boss_arena_config
		duration = float(boss.phase_data()["duration"])
	else:
		var available: Array = _enemy()["patterns"]
		pattern = _force_pattern if available.has(_force_pattern) else available[_pattern_index % available.size()]
		_pattern_index += 1
		definition = config["patterns"][pattern]
		duration = float(_enemy()["duration"])
	_enter(Phase.DEFENSE if letters.is_empty() else Phase.HUNT)
	view.banner.set_animation("defense", 0.0)
	if letters.is_empty():
		view.defense(definition["name"])
	else:
		view.hunt_question(question)
	view.arena.tempo = float(boss.options.get("tempo", view.battle_tempo())) if boss != null else view.battle_tempo()
	var standing := view.arena.knight.position
	var first_wave := boss.attack_index == 1 if boss != null else _pattern_index == 1
	view.arena.start(arena_config, definition, _difficulty, duration, _hitboxes, letters, first_wave)
	if boss != null:
		view.arena.knight.position = standing
	_cue("ink")
	_refresh()


func _hit(damage: int) -> void:
	if phase not in [Phase.DEFENSE, Phase.HUNT]:
		return
	control_errors += 1
	var previous_hp := hero_hp
	if not _immortal:
		hero_hp = maxi(0, hero_hp - damage)
	if boss != null:
		boss.stats["hits"] += 1
		boss.stats["damage"] += previous_hp - hero_hp
	if hero_hp == 0:
		if boss != null:
			_finish_boss(false)
		else:
			view.arena.stop()
			_enter(Phase.DEFEAT)
			view.banner.set_animation("", 0.0)
			view.outcome("Поражение", "Орфографических ошибок: %s · попаданий: %s" % [errors, control_errors], false)
	_refresh()


func _block() -> void:
	blocks += 1
	_gain(int(config["shield"]["light_per_block"]))
	_cue("select")
	_refresh()


func _defense_completed(perfect: bool) -> void:
	if perfect:
		perfects += 1
		_gain(int(config["light"]["perfect_gain"]))
	if phase == Phase.DEFENSE:
		_enter(Phase.BETWEEN)
		view.arena.stop()
		if boss != null:
			view.show_word_box()
		view.status.text = "Безупречная защита" if perfect else "Контратака закончилась"
	_refresh()


func _victory() -> void:
	_enter(Phase.VICTORY)
	view.banner.set_animation("victory", 0.0)
	_cue("victory")
	view.outcome("Победа", "Орфографических ошибок: %s · попаданий: %s · блоков: %s" % [errors, control_errors, blocks], _has_next())
	_refresh()


func _advance_outcome() -> void:
	if phase == Phase.VICTORY and _has_next():
		next_enemy()
	elif phase in [Phase.VICTORY, Phase.DEFEAT]:
		open_menu()


func _boss_impact() -> void:
	enemy_hp = maxi(boss.finish_hp(), enemy_hp)
	boss.golden_hit(enemy_hp)
	view.banner.boss_art.tentacles = boss.tentacles
	if boss.last_clean >= 0:
		view.status.text = "Очищен участок арены"
		_show_flood_map(true)
		_cue("cleanse")
	else:
		_cue("gold")


func _show_flood_map(highlight := false) -> void:
	var tiles: Array[Array] = []
	for id: int in boss.flooded:
		tiles.append(boss.tile_rect(id))
	var cleared: Array = []
	var progress := 0.0
	if highlight and boss.last_clean >= 0:
		cleared = boss.tile_rect(boss.last_clean)
		var timing: Dictionary = config["timing"]
		progress = inverse_lerp(float(timing["impact"]), float(boss.definition["strike_time"]), _elapsed)
	view.flood_map(tiles, cleared, progress)


func _resolve_boss_strike() -> void:
	if enemy_hp > boss.finish_hp() and not boss.cleared_enough():
		_begin_arena()
	elif boss.stage == 2:
		view.arena.stop()
		_enter(Phase.BOSS_END)
		view.boss_message("Чернила оседают. Вода успокаивается.")
		view.banner.set_animation("victory", 0.0)
		_boss_music.stop()
		_cue("victory")
	elif boss.is_stage_test():
		_finish_boss(true)
	else:
		_next_boss_phase()


func _finish_boss(won: bool) -> void:
	view.arena.stop()
	_boss_music.stop()
	_enter(Phase.VICTORY if won else Phase.DEFEAT)
	view.boss_next_phase.disabled = true
	if not won or boss.stage < 2:
		view.banner.set_animation("", 0.0)
	var title := "Поражение"
	if won:
		title = "Фаза пройдена" if boss.is_stage_test() else "Победа"
	view.boss_outcome(title, boss.result_text(hero_hp))


func _physics_process(delta: float) -> void:
	if phase == Phase.MENU or intro.visible:
		return
	_elapsed += delta
	if boss != null and phase not in [Phase.VICTORY, Phase.DEFEAT, Phase.BOSS_END]:
		boss.tick(delta)
	var timing: Dictionary = config["timing"]
	match phase:
		Phase.INTRO:
			var progress := _elapsed / float(timing["intro"])
			view.banner.set_animation("notice", progress)
			view.transition(progress)
			if _elapsed >= float(timing["intro"]):
				_show_word()
		Phase.STRIKE:
			var duration := float(boss.definition["strike_time"]) if boss != null else float(timing["strike"])
			var impact := float(timing["impact"])
			view.banner.set_animation("strike", _elapsed / duration, _powered_strike, impact / duration)
			if not _struck and _elapsed >= impact:
				_struck = true
				var key := "powered_damage" if _powered_strike else "sword_damage"
				enemy_hp = maxi(0, enemy_hp - int(config["hero"][key]))
				if boss != null:
					_boss_impact()
				else:
					_cue("gold")
				_refresh()
			if boss != null and _struck and boss.last_clean >= 0:
				_show_flood_map(true)
			if _elapsed >= duration:
				if boss != null:
					_resolve_boss_strike()
				elif enemy_hp == 0:
					_victory()
				elif _hunt_mode:
					_show_word()
				else:
					_begin_arena()
		Phase.REVEAL:
			if _elapsed >= float(timing["wrong_answer"]):
				if _hunt_mode:
					_show_word()
				else:
					_begin_arena()
		Phase.DEFENSE, Phase.HUNT:
			view.arena.advance(delta, view.direction(), view.guard_held())
			if phase in [Phase.DEFENSE, Phase.HUNT]:
				view.banner.defense_time = view.arena.elapsed
			if phase == Phase.DEFENSE:
				var remaining := view.arena.time_left()
				var feedback := (" · " + _round_miss) if not _round_miss.is_empty() and _elapsed < 2.0 else ""
				var patterns: Dictionary = config["boss"]["patterns"] if boss != null else config["patterns"]
				view.status.text = "%s · %.1f с%s" % [patterns[pattern]["name"], remaining, feedback]
			_refresh_debug()
		Phase.BETWEEN:
			if _elapsed >= float(timing["between"]):
				_show_word()
		Phase.VICTORY:
			if boss == null:
				view.banner.set_animation("victory", _elapsed / .70)
		Phase.BOSS_SHIFT:
			var duration := float(config["boss"]["transition_time"])
			view.banner.set_animation("phase_in", _elapsed / duration)
			if _elapsed >= duration:
				if boss.stage == 0:
					_show_word()
				else:
					_begin_arena()
		Phase.BOSS_END:
			var duration := float(config["boss"]["victory_time"])
			view.banner.set_animation("victory", _elapsed / duration)
			if _elapsed >= duration:
				_finish_boss(true)


func _refresh() -> void:
	if boss != null:
		view.vitals(hero_hp, enemy_hp, boss.max_hp, light, int(config["light"]["capacity"]), boss.definition["name"])
		view.boss_phase.text = boss.phase_data()["name"]
		if boss.stage == 0:
			view.boss_phase.text += " · активных щупалец %d" % boss.tentacles
	else:
		view.vitals(hero_hp, enemy_hp, int(_enemy()["hp"]), light, int(config["light"]["capacity"]), _enemy()["name"])
	_refresh_debug()


func _refresh_debug() -> void:
	if not _debug:
		return
	var block_stats := " · блоки %s" % blocks if boss == null else ""
	view.debug_text.text = "%s · %s · %s снарядов · %s луж\nОрфография %s · попадания %s%s · чистые фазы %s · к повтору %s" % [
		Phase.keys()[phase], pattern if not pattern.is_empty() else "—", view.arena.bullets.size(), view.arena.puddles.size(),
		errors, control_errors, block_stats, perfects, words.reviews.size(),
	]


func _enter(next_phase: Phase) -> void:
	phase = next_phase
	_elapsed = 0.0


func _gain(amount: int) -> void:
	light = mini(int(config["light"]["capacity"]), light + amount)


func _enemy() -> Dictionary:
	return config["enemies"][enemy_index]


func _has_next() -> bool:
	return boss == null and enemy_index + 1 < config["enemies"].size()


func _cue(key: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	audio.stream = SFX[key]
	audio.play()


func _boss_warning(_fire_at: float) -> void:
	if boss != null and view.arena.elapsed - _last_boss_warning >= .45:
		_last_boss_warning = view.arena.elapsed
		_cue("warning")


func _boss_attack_sound(at: float) -> void:
	if boss != null and at - _last_boss_impact >= .34:
		_last_boss_impact = at
		_cue("impact")


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE and phase != Phase.MENU:
		open_menu()
	elif phase == Phase.WORD:
		if event.keycode >= KEY_1 and event.keycode <= KEY_6:
			var index: int = event.keycode - KEY_1
			if index < question["options"].size():
				answer(question["options"][index])
		elif event.unicode != 0:
			answer(String.chr(event.unicode).to_upper())
