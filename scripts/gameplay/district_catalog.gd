extends RefCounted
## Adjacent segments share a district for six segments. Separate RNG streams
## prevent decorative changes or server render settings from changing gameplay.
const DISTRICT_LENGTH := 6
const DISTRICTS := [
	{"id": "downtown", "height": Vector2(18, 30), "tint": Color(0.28, 0.38, 0.48), "stations": [0, 4], "traffic": 0.82},
	{"id": "old_town", "height": Vector2(8, 15), "tint": Color(0.48, 0.39, 0.32), "stations": [0, 1], "traffic": 0.60},
	{"id": "riverside", "height": Vector2(7, 13), "tint": Color(0.34, 0.46, 0.42), "stations": [2, 3], "traffic": 0.56},
	{"id": "industrial", "height": Vector2(5, 10), "tint": Color(0.50, 0.49, 0.43), "stations": [2, 5], "traffic": 0.36}
]

static func get_district(world_seed: int, segment_index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var block := floori(float(maxi(segment_index - 1, 0)) / DISTRICT_LENGTH)
	rng.seed = world_seed + (block + 1) * 73009
	return DISTRICTS[rng.randi_range(0, DISTRICTS.size() - 1)].duplicate(true)
