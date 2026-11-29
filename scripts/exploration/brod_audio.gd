extends Node2D

enum Sound { STEP, STONE, BOWL, ROPE }

const SAMPLE_RATE := 22050

var samples: Array[AudioStreamWAV] = []


func _ready() -> void:
	samples = [
		_make_sound(0.11, [73.0], 28.0, 0.72),
		_make_sound(0.32, [155.0, 228.0, 347.0], 17.0, 0.22),
		_make_sound(2.6, [447.0, 710.0, 1059.0, 1574.0], 2.5, 0.025),
		_make_sound(0.25, [96.0, 175.0], 19.0, 0.43),
	]


func play_sound(sound: Sound, at: Vector2) -> void:
	var player := AudioStreamPlayer2D.new()
	player.stream = samples[sound]
	player.max_distance = 660.0
	player.attenuation = 1.2
	player.volume_db = -20.0 if sound == Sound.STEP else -7.0
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()


func _make_sound(duration: float, frequencies: Array, decay: float, noise: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	var random := RandomNumberGenerator.new()
	random.seed = 724
	var frame_count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(frame_count * 2)
	for i: int in range(frame_count):
		var time := float(i) / SAMPLE_RATE
		var wave := 0.0
		for partial: int in range(frequencies.size()):
			wave += sin(TAU * frequencies[partial] * time) * exp(-time * partial * 2.0) / (1.0 + partial)
		var envelope := minf(time * 420.0, 1.0) * exp(-decay * time)
		var sample := (wave * 0.57 + random.randf_range(-noise, noise)) * envelope
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 30000.0))
	stream.data = data
	return stream
