extends SceneTree

const RunnerMovement = preload("res://scripts/gameplay/runner_movement.gd")
const CollisionSystem = preload("res://scripts/gameplay/collision_system.gd")
const PowerUpSystem = preload("res://scripts/gameplay/powerup_system.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20.0, 1.0, 20.0)
	floor_shape.shape = floor_box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var runner := CharacterBody3D.new()
	runner.collision_layer = 0
	runner.collision_mask = 1
	runner.position.y = 0.05
	var capsule_node := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.65
	capsule_node.shape = capsule
	capsule_node.position.y = 0.83
	runner.add_child(capsule_node)
	root.add_child(runner)
	var movement := RunnerMovement.new()
	root.add_child(movement)
	movement.configure(runner, capsule_node, null)
	# A stationary body does not necessarily contact the floor until the
	# first downward motion. Settle through real physics steps.
	for _frame in 6:
		await physics_frame
		runner.velocity = Vector3(0, -3.0, 0)
		runner.move_and_slide()
	if not runner.is_on_floor():
		_fail("Test runner did not settle on the floor.")
		return
	movement.tick(1.0 / 60.0, {"jump": true})
	if runner.velocity.y <= 0.0:
		_fail("Jump did not apply upward velocity.")
		return
	if movement.sliding:
		_fail("Runner entered slide while airborne.")
		return
	runner.position.y = 0.05
	runner.velocity = Vector3.ZERO
	for _frame in 6:
		await physics_frame
		runner.velocity = Vector3(0, -3.0, 0)
		runner.move_and_slide()
	movement.tick(1.0 / 60.0, {"slide": true})
	if not movement.sliding:
		_fail("Grounded slide did not activate.")
		return
	if not is_equal_approx(capsule.height, 0.9):
		_fail("Slide collision capsule height was not reduced.")
		return
	for _frame in 55:
		movement.tick(1.0 / 60.0, {})
	if movement.sliding:
		_fail("Slide did not expire after its configured duration.")
		return
	if not is_equal_approx(capsule.height, 1.65):
		_fail("Collision capsule did not restore after slide.")
		return
	var powerups := PowerUpSystem.new()
	root.add_child(powerups)
	var collision := CollisionSystem.new()
	root.add_child(collision)
	collision.configure(runner, movement, powerups)
	var crash_count := 0
	collision.runner_crashed.connect(func() -> void: crash_count += 1)
	var hazard := StaticBody3D.new()
	hazard.add_to_group("hazards")
	root.add_child(hazard)
	if crash_count != 0:
		_fail("Collision system emitted an unexpected crash.")
		return
	print("GAMEPLAY_PHYSICS_SMOKE_OK jump=1 grounded_slide=1 slide_restore=1 collision_setup=1")
	quit(0)

func _fail(message: String) -> void:
	push_error("GAMEPLAY_PHYSICS_SMOKE_FAILED: " + message)
	quit(1)
