extends RefCounted
## Visual variants for procedural metro and freight train obstacles.

const PASSING_VARIANTS := [
	{"id": "metro", "display_name": "Metro Service", "speed_min": 7.0, "speed_max": 9.0, "body_color": Color(0.10, 0.36, 0.56)},
	{"id": "express", "display_name": "Express Train", "speed_min": 10.0, "speed_max": 13.0, "body_color": Color(0.52, 0.19, 0.14)},
	{"id": "regional", "display_name": "Regional Service", "speed_min": 8.0, "speed_max": 10.0, "body_color": Color(0.12, 0.40, 0.32)}
]

const VARIANTS := [
	{"id": "blue_metro", "display_name": "Blue Metro"},
	{"id": "red_express", "display_name": "Red Express"},
	{"id": "green_service", "display_name": "Green Service"}
]

static func get_variant(index: int) -> Dictionary:
	return VARIANTS[clampi(index, 0, VARIANTS.size() - 1)].duplicate(true)

static func choose_variant(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(0, VARIANTS.size() - 1)

static func all_variants() -> Array:
	return VARIANTS.duplicate(true)

static func get_passing_variant(index: int) -> Dictionary:
	return PASSING_VARIANTS[clampi(index, 0, PASSING_VARIANTS.size() - 1)].duplicate(true)

static func choose_passing_variant(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(0, PASSING_VARIANTS.size() - 1)

static func all_passing_variants() -> Array:
	return PASSING_VARIANTS.duplicate(true)
