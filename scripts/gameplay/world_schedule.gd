extends RefCounted
## Pure, seekable simulation functions: same seed and elapsed time return the
## same state independently of frame rate, streaming history or rendering.
const DAY_LENGTH := 240.0
const WEATHER_LENGTH := 75.0
const WEATHER_TRANSITION := 10.0

static func weather_at_slot(seed_value: int, slot: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + (maxi(slot, 0) + 1) * 65537
	var roll := rng.randf()
	if roll < 0.48:
		return "clear"
	if roll < 0.70:
		return "rain"
	if roll < 0.87:
		return "fog"
	return "snow"

static func sample(seed_value: int, seconds: float) -> Dictionary:
	var elapsed := maxf(0.0, seconds)
	var phase := fposmod(elapsed + float(posmod(seed_value, int(DAY_LENGTH))), DAY_LENGTH) / DAY_LENGTH
	var slot := floori(elapsed / WEATHER_LENGTH)
	var time_id := "sunset"
	if phase < 0.20 or phase >= 0.82:
		time_id = "night"
	elif phase < 0.30:
		time_id = "sunrise"
	elif phase < 0.70:
		time_id = "day"
	return {
		"phase": phase, "daylight": 0.5 - 0.5 * cos(phase * TAU), "time_id": time_id,
		"weather": weather_at_slot(seed_value, slot), "previous_weather": weather_at_slot(seed_value, slot - 1),
		"weather_blend": clampf(fposmod(elapsed, WEATHER_LENGTH) / WEATHER_TRANSITION, 0.0, 1.0)
	}

## Decorative train path. Segments on the same side are at least 72 m apart,
## and the full swept envelope is < 72 m. No moving gameplay colliders.
static func train_pose(seconds: float, phase_offset: float, speed: float, direction: float, dwell: float) -> Dictionary:
	var leg := 39.0 / maxf(speed, 1.0)
	var cycle := 2.0 * leg + dwell + 6.0
	var t := fposmod(seconds + phase_offset, cycle)
	var progress := 0.0
	var velocity := 0.0
	if t < leg:
		var u := t / leg
		progress = 0.5 * smoothstep(0.0, 1.0, u)
		velocity = speed * 4.0 * u * (1.0 - u)
	elif t < leg + dwell:
		progress = 0.5
	elif t < 2.0 * leg + dwell:
		var u := (t - leg - dwell) / leg
		progress = 0.5 + 0.5 * smoothstep(0.0, 1.0, u)
		velocity = speed * 4.0 * u * (1.0 - u)
	else:
		progress = 1.0
	return {"z": lerpf(-44.0, 8.0, progress if direction > 0 else 1.0 - progress),
		"speed": velocity, "visible": t < 2.0 * leg + dwell}
