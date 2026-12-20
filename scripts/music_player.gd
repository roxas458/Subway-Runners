extends Node
## Generates a short original chiptune-style loop at runtime; no external music assets.

var player: AudioStreamPlayer
var enabled := true

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = "Master"
	add_child(player)
	player.stream = _build_original_loop()
	player.volume_db = -8.0
	if enabled:
		player.play()

func set_enabled(value: bool) -> void:
	enabled = value
	if not is_instance_valid(player):
		return
	if enabled and not player.playing:
		player.play()
	elif not enabled and player.playing:
		player.stop()

func _build_original_loop() -> AudioStreamWAV:
	const RATE := 11025
	const BPM := 112.0
	const BEAT := 60.0 / BPM
	const BARS := 4
	var seconds := BEAT * 4.0 * BARS
	var sample_count := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var roots := [130.81, 98.00, 110.00, 87.31]
	var melody := [523.25, 392.00, 440.00, 349.23, 392.00, 329.63, 293.66, 261.63]
	for sample_index in range(sample_count):
		var time := float(sample_index) / RATE
		var beat_index := int(time / BEAT)
		var bar_index := int(time / (BEAT * 4.0)) % BARS
		var beat_phase := fmod(time, BEAT)
		var bass_frequency: float = roots[bar_index]
		var melody_frequency: float = melody[(beat_index * 2 + int(time / (BEAT * 0.5))) % melody.size()]
		var bass := sin(TAU * bass_frequency * time) * 0.12
		var chord := sin(TAU * bass_frequency * 2.0 * time) * 0.045
		var note_envelope := 1.0 if beat_phase < BEAT * 0.42 else 0.0
		var lead := sin(TAU * melody_frequency * time) * 0.075 * note_envelope
		var pulse := sin(TAU * 65.41 * time) * 0.025 * (1.0 - beat_phase / BEAT)
		var fade := minf(1.0, float(sample_index) / 80.0) * minf(1.0, float(sample_count - sample_index) / 80.0)
		var sample_value := clampf((bass + chord + lead + pulse) * fade, -0.85, 0.85)
		data.encode_s16(sample_index * 2, int(sample_value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream
