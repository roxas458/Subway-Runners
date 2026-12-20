extends RefCounted
## Seeded world-event selection. Events are visual/gameplay themes, not global random state.

const EVENTS := {
	"normal": {"display_name": "Regular Service", "station": false, "passing_train": false},
	"station": {"display_name": "Metro Station", "station": true, "passing_train": false},
	"express": {"display_name": "Express Train", "station": false, "passing_train": true},
	"maintenance": {"display_name": "Track Maintenance", "station": false, "passing_train": false}
}

static func get_definition(event_id: String) -> Dictionary:
	return EVENTS.get(event_id, EVENTS["normal"]).duplicate(true)

static func choose_event(rng: RandomNumberGenerator, difficulty: Dictionary, segment_index: int) -> String:
	if segment_index > 2 and rng.randf() < float(difficulty.get("event_chance", 0.12)):
		var roll := rng.randf()
		if roll < 0.42:
			return "station"
		if roll < 0.76:
			return "express"
		return "maintenance"
	if segment_index > 2 and segment_index % 4 == 0:
		return "station"
	return "normal"
