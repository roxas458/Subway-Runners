extends SceneTree

const RunnerMovement = preload("res://scripts/gameplay/runner_movement.gd")
const CollisionSystem = preload("res://scripts/gameplay/collision_system.gd")
const PowerUpCatalog = preload("res://scripts/gameplay/powerup_catalog.gd")
const PowerUpSystem = preload("res://scripts/gameplay/powerup_system.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var movement := RunnerMovement.new()
	root.add_child(movement)
	movement.set_lane_delta(-1)
	if movement.lane != 0:
		_fail("RunnerMovement did not clamp left lane.")
		return
	movement.set_lane_delta(-1)
	if movement.lane != 0:
		_fail("RunnerMovement allowed lane below zero.")
		return
	movement.set_lane_delta(8)
	if movement.lane != 2:
		_fail("RunnerMovement did not clamp right lane.")
		return
	movement.apply_authoritative_state(1, 17.0, false, "run")
	if movement.lane != 1 or movement.forward_speed != 17.0:
		_fail("RunnerMovement did not apply authoritative state.")
		return
	if PowerUpCatalog.all_ids().size() != 3:
		_fail("Power-up catalog should contain three definitions.")
		return
	for kind in ["magnet", "shield", "boost"]:
		var definition: Dictionary = PowerUpCatalog.get_definition(kind)
		if definition.is_empty() or float(definition["duration"]) <= 0.0:
			_fail("Missing power-up catalog definition: " + kind)
			return
	if PowerUpCatalog.has_powerup("unknown"):
		_fail("Power-up catalog accepted an unknown identifier.")
		return
	var powerups := PowerUpSystem.new()
	root.add_child(powerups)
	powerups.activate("magnet")
	if not powerups.is_magnet_active():
		_fail("Catalog-backed magnet activation failed.")
		return
	powerups.activate("not_a_powerup")
	if not powerups.is_magnet_active():
		_fail("Unknown power-up changed active effects.")
		return
	var collision := CollisionSystem.new()
	root.add_child(collision)
	var runner := CharacterBody3D.new()
	root.add_child(runner)
	collision.configure(runner, movement, powerups)
	if collision.runner != runner:
		_fail("CollisionSystem did not accept runner dependency.")
		return
	print("MOVEMENT_COLLISION_MODULES_SMOKE_OK lane_clamp=1 authoritative_state=1 catalog=3 collision_setup=1")
	quit(0)

func _fail(message: String) -> void:
	push_error("MOVEMENT_COLLISION_MODULES_SMOKE_FAILED: " + message)
	quit(1)