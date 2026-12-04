extends "res://scripts/battle_lab/inkling_duel.gd"

const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const LakeArena := preload("res://scripts/battle_lab/klyaksa_arena.gd")
const LAKE_LOOP := preload("res://assets/battle_lab/sfx/lake-loop.wav")
const WARNING := preload("res://assets/battle_lab/sfx/lake-warning.wav")
const CLEANSE := preload("res://assets/battle_lab/sfx/lake-cleanse.wav")

@export_range(-1, 2) var practice_phase := -1

var boss := Boss.new()
var enemy_hp := 0
var _phase_transition := false
var _last_warning := -1.0
var _damage := 0
var _music: AudioStreamPlayer


func _ready() -> void:
	_music = AudioStreamPlayer.new()
	var loop := LAKE_LOOP.duplicate() as AudioStreamWAV
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_music.stream = loop
	_music.volume_db = -15.0
	add_child(_music)
	arena.volley_warned.connect(_warn)
	super._ready()


func _load_config(lab_config: Dictionary) -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Boss.DATA))
	boss.start(data, {"stage": practice_phase})
	var settings := boss.arena_config(lab_config)
	data["arena"] = settings["arena"]
	data["hero"] = settings["hero"]
	data["words_per_phase"] = 4
	data["defeat_time"] = data["victory_time"]
	data["victory"] = "Клякса повержена"
	(arena as LakeArena).boss = boss
	_damage = int(lab_config["hero"]["sword_damage"])
	return data


func restart() -> void:
	if not is_node_ready():
		return
	boss.start(config, {"stage": practice_phase})
	_phase_transition = false
	_music.stop()
	(arena as LakeArena).transition = -1.0
	super.restart()
	if practice_phase >= 0:
		intro.cancel()
		_reveal_arena()
		_begin_phase()


func _physics_process(delta: float) -> void:
	if not _phase_transition:
		super._physics_process(delta)
		return
	_state_time += delta
	var field := arena as LakeArena
	field.transition = minf(_state_time / float(config["transition_time"]), 1.0)
	if field.transition >= 1.0:
		field.transition = -1.0
		_phase_transition = false
		if phase_index == 0:
			_ask()
		else:
			_begin_wave()


func _ask() -> void:
	if state == State.INTRO:
		_begin_phase()
	else:
		_show_next_word()


func _begin_phase() -> void:
	phase_index = boss.stage
	enemy_hp = boss.phase_hp(phase_index)
	_wave_index = 0
	arena.stop()
	hud.show_for_intro()
	(arena as LakeArena).transition = 0.0
	_phase_transition = true
	_enter(State.SETTLE)
	_refresh()
	if DisplayServer.get_name() != "headless":
		_music.pitch_scale = [0.98, 1.02, 1.10][phase_index]
		if not _music.playing:
			_music.play()
	_play(impact, SHOT if phase_index == 2 else FIRE)


func _strike_landed() -> void:
	enemy_hp = maxi(boss.finish_hp(), enemy_hp - _damage)
	boss.golden_hit(enemy_hp)
	if boss.last_clean >= 0:
		_play(impact, CLEANSE)


func _finish_strike() -> void:
	if enemy_hp > boss.finish_hp() and not boss.cleared_enough():
		_begin_wave()
	elif phase_index == 2:
		_music.stop()
		_begin_enemy_defeat()
	elif practice_phase >= 0:
		_won()
	else:
		boss.enter_stage(phase_index + 1)
		_begin_phase()


func _begin_wave() -> void:
	_last_warning = -1.0
	_start_wave(boss.prepare_attack(boss.next_pattern("")), float(boss.phase_data()["duration"]))


func speed_multiplier() -> float:
	return 1.0


func _warn(_fire_at: float) -> void:
	if arena.elapsed - _last_warning >= .45:
		_play(impact, WARNING)
		_last_warning = arena.elapsed


func _volley_fired(at: float) -> void:
	if at - _last_fire >= .34:
		_play(impact, SHIELD_CLANG)
		_last_fire = at


func _hit(damage: int) -> void:
	super._hit(damage)
	if state == State.LOST:
		_music.stop()


func _won() -> void:
	_music.stop()
	_play(audio, WIN)
	var title: String = config["victory"] if practice_phase < 0 else "Фаза пройдена"
	hud.show_result(title, correct, _total_words(), mistakes, hits)
	_enter(State.WON)


func _total_words() -> int:
	return int(config["words_per_phase"]) if practice_phase >= 0 else super._total_words()


func _refresh() -> void:
	var progress := correct if practice_phase >= 0 else correct - phase_index * int(config["words_per_phase"])
	var name: String = config["phases"][phase_index]["name"]
	hud.refresh(health, correct, _total_words(), phase_index, progress, name.get_slice(" · ", 1))
