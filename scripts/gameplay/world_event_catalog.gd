extends RefCounted
## Seeded world-event selection. Events are visual/gameplay themes, not global random state.

const EVENTS := {
	"normal": {"display_name": "Regular Service", "station": false, "passing_train": false},
	"station": {"display_name": "Metro Station", "station": true, "passing_train": false},
	"express": {"display_name": "Express Train", "station": false, "passing_train": true},
	"maintenance": {"display_name": "Track Maintenance", "station": false, "passing_train": false},
	"junction": {"display_name": "Railway Junction", "station": false, "passing_train": true, "branch_tracks": true},
	"signal_failure": {"display_name": "Signal Disruption", "station": false, "passing_train": false, "signal_event": true}
}

static func get_definition(event_id: String) -> Dictionary:
	return EVENTS.get(event_id, EVENTS["normal"]).duplicate(true)

static func choose_event(rng: RandomNumberGenerator, difficulty: Dictionary, segment_index: int) -> String:
	if segment_index > 2 and rng.randf() < float(difficulty.get("event_chance", 0.12)):
		var roll := rng.randf()
		if roll < 0.34:
			return "station"
		if roll < 0.60:
			return "express"
		if roll < 0.78:
			return "maintenance"
		if roll < 0.91:
			return "junction"
		return "signal_failure"
	if segment_index > 2 and segment_index % 4 == 0:
		return "station"
	return "normal"
