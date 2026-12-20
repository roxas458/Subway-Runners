extends RefCounted
## Visual variants for procedural metro and freight train obstacles.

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
