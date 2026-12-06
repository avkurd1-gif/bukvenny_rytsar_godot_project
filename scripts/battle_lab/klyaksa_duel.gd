extends "res://scripts/battle_lab/inkling_duel.gd"

signal lake_won

const Boss := preload("res://scripts/battle_lab/lab_boss.gd")
const LakeArena := preload("res://scripts/battle_lab/klyaksa_arena.gd")
const LAKE_LOOP := preload("res://assets/battle_lab/sfx/lake-loop.wav")
const WARNING := preload("res://assets/battle_lab/sfx/lake-warning.wav")

@export_range(-1, 2) var practice_phase := -1

var boss := Boss.new()
var enemy_hp := 0
var battle_tempo := 1.0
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
	boss.start(data, practice_phase)
	var settings := boss.arena_config()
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
	boss.start(config, practice_phase)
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
		_show_next_word()


func _ask() -> void:
	if state == State.INTRO:
		_begin_phase()
	elif enemy_hp > boss.finish_hp():
		_show_next_word()
	elif practice_phase >= 0:
		_won()
	else:
		boss.stage += 1
		_begin_phase()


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


func _finish_strike() -> void:
	if phase_index == 2 and enemy_hp == 0:
		_music.stop()
		_begin_enemy_defeat()
	else:
		_begin_wave()


func _begin_wave() -> void:
	_last_warning = -1.0
	var credit := phase_index * int(config["words_per_phase"]) if practice_phase < 0 else 0
	arena.tempo = battle_tempo * (1.0 + (correct - credit) * float(config["speed_per_answer"]))
	_start_wave(boss.attack(_wave_index), float(boss.phase_data()["duration"]))
	hud.set_wave_hint("УКЛОНЯЙСЯ")


func speed_multiplier() -> float:
	# The arena tempo already scales warnings, attacks and droplets together.
	return 1.0


func _warn(fire_at: float) -> void:
	if is_equal_approx(fire_at, arena._preview_at):
		hud.set_wave_hint(boss.phase_data()["hint"])
	if arena.elapsed - _last_warning >= .45:
		_play(impact, WARNING)
		_last_warning = arena.elapsed


func _volley_fired(at: float) -> void:
	hud.set_wave_hint("УКЛОНЯЙСЯ")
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
	if practice_phase < 0:
		lake_won.emit()


func _total_words() -> int:
	return int(config["words_per_phase"]) if practice_phase >= 0 else super._total_words()


func _refresh() -> void:
	var progress := correct if practice_phase >= 0 else correct - phase_index * int(config["words_per_phase"])
	var name: String = config["phases"][phase_index]["name"]
	hud.refresh(health, correct, _total_words(), phase_index, progress, name.get_slice(" · ", 1))
