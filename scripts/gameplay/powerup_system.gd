extends Node
## Owns timed power-up effects and shield charges for one runner.
signal changed(kind: String, seconds_left: float)
signal shield_consumed

const PowerUpCatalog = preload("res://scripts/gameplay/powerup_catalog.gd")

var magnet_time := 0.0
var shield_time := 0.0
var boost_time := 0.0
var shield_charges := 0
var displayed_powerup := ""

func tick(delta: float) -> void:
	magnet_time = maxf(0.0, magnet_time - delta)
	shield_time = maxf(0.0, shield_time - delta)
	if shield_time == 0.0:
		shield_charges = 0
	boost_time = maxf(0.0, boost_time - delta)
	_update_signal()

func apply_authoritative_state(kind: String, seconds_left: float) -> void:
	magnet_time = seconds_left if kind == "magnet" else 0.0
	shield_time = seconds_left if kind == "shield" else 0.0
	boost_time = seconds_left if kind == "boost" else 0.0
	shield_charges = 1 if kind == "shield" and seconds_left > 0.0 else 0
	_update_signal(true)

func activate(kind: String) -> void:
	var definition := PowerUpCatalog.get_definition(kind)
	if definition.is_empty():
		push_warning("PowerUpSystem: unknown power-up '%s'." % kind)
		return
	var duration := float(definition["duration"])
	match kind:
		"magnet":
			magnet_time = duration
		"shield":
			shield_time = duration
			shield_charges = 1
		"boost":
			boost_time = duration
	_update_signal(true)

func consume_shield() -> bool:
	if shield_charges <= 0 and shield_time <= 0.0:
		return false
	shield_charges = 0
	shield_time = 0.0
	changed.emit("shield_used", 0.0)
	return true

func is_magnet_active() -> bool:
	return magnet_time > 0.0

func is_boost_active() -> bool:
	return boost_time > 0.0

func active_kind() -> String:
	if magnet_time > 0.0:
		return "magnet"
	if shield_time > 0.0:
		return "shield"
	if boost_time > 0.0:
		return "boost"
	return ""

func seconds_left() -> float:
	return maxf(magnet_time, maxf(shield_time, boost_time))

func _update_signal(force: bool = false) -> void:
	var current := active_kind()
	if force or current != displayed_powerup:
		displayed_powerup = current
		changed.emit(current, seconds_left())
