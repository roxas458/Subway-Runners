extends RefCounted
## Canonical metadata for gameplay power-ups. Runtime effects live in PowerUpSystem.

const DEFINITIONS := {
	"magnet": {
		"display_name": "Coin Magnet",
		"duration": 9.0,
		"description": "Attracts nearby coins.",
		"effect": "magnet"
	},
	"shield": {
		"display_name": "Shield",
		"duration": 12.0,
		"description": "Blocks one hazard collision.",
		"effect": "shield"
	},
	"boost": {
		"display_name": "Speed Boost",
		"duration": 5.0,
		"description": "Temporarily increases running speed.",
		"effect": "boost"
	}
}

static func get_definition(kind: String) -> Dictionary:
	return DEFINITIONS.get(kind, {}).duplicate(true)

static func has_powerup(kind: String) -> bool:
	return DEFINITIONS.has(kind)

static func all_ids() -> Array[String]:
	var result: Array[String] = []
	for kind in DEFINITIONS:
		result.append(kind)
	return result
