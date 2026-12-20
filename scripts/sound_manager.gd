extends Node
## Lightweight original one-shot tones for pickups and interface feedback.

var player: AudioStreamPlayer
var enabled := true

func _ready() -> void:
	player = AudioStreamPlayer.new()
	player.bus = "Master"
	add_child(player)

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled and is_instance_valid(player):
		player.stop()

func play_effect(kind: String) -> void:
	if not enabled or not is_instance_valid(player):
		return
	var frequency := 660.0
	var duration := 0.11
	match kind:
		"coin":
			frequency = 880.0
			duration = 0.075
		"powerup":
			frequency = 520.0
			duration = 0.19
		"crash":
			frequency = 150.0
			duration = 0.28
		"ui":
			frequency = 740.0
			duration = 0.06
	player.stream = _make_tone(frequency, duration)
	player.play()

func _make_tone(frequency: float, duration: float) -> AudioStreamWAV:
	const RATE := 11025
	var count := int(RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for index in range(count):
		var progress := float(index) / float(count)
		var envelope := (1.0 - progress) * minf(1.0, progress * 18.0)
		var sample_value := sin(TAU * frequency * float(index) / RATE) * envelope * 0.22
		bytes.encode_s16(index * 2, int(sample_value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream
