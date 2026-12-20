extends RefCounted
## Canonical obstacle definitions used by procedural world generation.

const DEFINITIONS := {
	"barrier": {"display_name": "Track Barrier", "kind": "ground", "weight": 5, "hint": "Jump over it."},
	"crate": {"display_name": "Cargo Crate", "kind": "ground", "weight": 3, "hint": "Jump over it."},
	"overhead_gate": {"display_name": "Overhead Signal Gate", "kind": "overhead", "weight": 4, "hint": "Slide underneath."},
	"train": {"display_name": "Stopped Train", "kind": "train", "weight": 2, "hint": "Change lanes."}
}

static func get_definition(obstacle_id: String) -> Dictionary:
	return DEFINITIONS.get(obstacle_id, {}).duplicate(true)

static func all_ids() -> Array[String]:
	var result: Array[String] = []
	for obstacle_id in DEFINITIONS:
		result.append(obstacle_id)
	return result

static func choose_id(rng: RandomNumberGenerator, difficulty_level: int, allow_train: bool = true) -> String:
	var candidates: Array[String] = ["barrier", "crate", "overhead_gate"]
	if allow_train and difficulty_level >= 2:
		candidates.append("train")
	var total_weight := 0
	for candidate in candidates:
		total_weight += int(DEFINITIONS[candidate]["weight"])
	var roll := rng.randi_range(1, total_weight)
	for candidate in candidates:
		roll -= int(DEFINITIONS[candidate]["weight"])
		if roll <= 0:
			return candidate
	return "barrier"
