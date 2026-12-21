extends Node3D
## One independently seeded, recyclable railway segment.

var segment_index := 0
var segment_seed := 0
var event_id := "normal"
var difficulty_level := 1
var ambient_actors: Array[Node3D] = []
var city_buildings: Array[Node3D] = []

func configure(index: int, seed_value: int, event_value: String, difficulty_value: int) -> void:
	segment_index = index
	segment_seed = seed_value
	event_id = event_value
	difficulty_level = difficulty_value
	set_meta("segment_index", segment_index)
	set_meta("segment_seed", segment_seed)
	set_meta("world_event", event_id)
	set_meta("difficulty_level", difficulty_level)

