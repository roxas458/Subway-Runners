extends RefCounted
## Deterministic distance-based difficulty profile shared by every world generator.

static func get_profile(distance: float) -> Dictionary:
	var safe_distance := maxf(0.0, distance)
	var level := 1 + int(floor(safe_distance / 900.0))
	var progress := clampf(safe_distance / 7200.0, 0.0, 1.0)
	return {
		"level": level,
		"progress": progress,
		"obstacle_count": 1 + mini(2, int(floor(progress * 3.0))),
		"train_chance": lerpf(0.08, 0.28, progress),
		"powerup_chance": lerpf(0.34, 0.22, progress),
		"coin_count": 5 + mini(4, int(floor(progress * 4.0))),
		"event_chance": lerpf(0.12, 0.34, progress)
	}

static func get_segment_profile(segment_index: int, segment_length: float) -> Dictionary:
	return get_profile(maxf(0.0, float(segment_index - 1) * segment_length))
