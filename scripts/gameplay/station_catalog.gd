extends RefCounted
## Stable IDs, geometry variants and palettes for procedural stations.
const STATIONS := [
	{"id": "central", "name": "CENTRAL", "colors": [Color(0.16, 0.29, 0.38), Color(0.12, 0.22, 0.30)]},
	{"id": "underground", "name": "OLD TOWN", "colors": [Color(0.30, 0.25, 0.20), Color(0.40, 0.32, 0.22)]},
	{"id": "terminal", "name": "NORTH TERMINAL", "colors": [Color(0.20, 0.32, 0.29), Color(0.14, 0.26, 0.27)]},
	{"id": "suburban", "name": "RIVERSIDE", "colors": [Color(0.27, 0.34, 0.38), Color(0.18, 0.28, 0.34)]},
	{"id": "interchange", "name": "CITY INTERCHANGE", "colors": [Color(0.22, 0.25, 0.31), Color(0.12, 0.17, 0.24)]},
	{"id": "freight", "name": "CARGO DEPOT", "colors": [Color(0.36, 0.30, 0.23), Color(0.25, 0.28, 0.25)]}
]

static func get_definition(variant: int) -> Dictionary:
	return STATIONS[posmod(variant, STATIONS.size())].duplicate(true)

static func choose_variant(rng: RandomNumberGenerator, district: Dictionary) -> int:
	var variants: Array = district["stations"]
	return int(variants[rng.randi_range(0, variants.size() - 1)])
