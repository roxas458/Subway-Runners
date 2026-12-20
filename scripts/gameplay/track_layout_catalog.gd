extends RefCounted
## Deterministic railway segment layout profiles.

const LAYOUTS := {
	"standard": {"display_name": "Standard Run", "obstacle_start_z": -8.0, "obstacle_spacing": 8.0, "prefer_train": false, "powerup_z": -27.0},
	"staggered": {"display_name": "Staggered Crossing", "obstacle_start_z": -7.0, "obstacle_spacing": 9.0, "prefer_train": false, "powerup_z": -29.0},
	"express_corridor": {"display_name": "Express Corridor", "obstacle_start_z": -10.0, "obstacle_spacing": 8.0, "prefer_train": true, "powerup_z": -26.0},
	"maintenance_weave": {"display_name": "Maintenance Weave", "obstacle_start_z": -6.0, "obstacle_spacing": 10.0, "prefer_train": false, "powerup_z": -30.0}
}

static func get_definition(layout_id: String) -> Dictionary:
	return LAYOUTS.get(layout_id, LAYOUTS["standard"]).duplicate(true)

static func choose_layout(rng: RandomNumberGenerator, difficulty: Dictionary, event_id: String) -> String:
	if event_id == "maintenance":
		return "maintenance_weave"
	if event_id == "express":
		return "express_corridor"
	var progress := float(difficulty.get("progress", 0.0))
	if progress > 0.25 and rng.randf() < 0.38:
		return "staggered"
	return "standard"

static func all_ids() -> Array[String]:
	var result: Array[String] = []
	for layout_id in LAYOUTS:
		result.append(layout_id)
	return result
