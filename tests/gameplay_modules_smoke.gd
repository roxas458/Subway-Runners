extends SceneTree

const RunnerInput = preload("res://scripts/gameplay/runner_input.gd")
const PowerUpSystem = preload("res://scripts/gameplay/powerup_system.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var input := RunnerInput.new()
	root.add_child(input)
	input._handle_swipe(Vector2(-100, 4))
	var commands: Dictionary = input.consume_commands()
	if int(commands["lane_delta"]) != -1:
		_fail("Left swipe did not request the left lane.")
		return
	if int(input.consume_commands()["lane_delta"]) != 0:
		_fail("RunnerInput did not clear consumed commands.")
		return
	input._handle_swipe(Vector2(0, -100))
	if not bool(input.consume_commands()["jump"]):
		_fail("Up swipe did not request a jump.")
		return
	input._handle_swipe(Vector2(0, 100))
	if not bool(input.consume_commands()["slide"]):
		_fail("Down swipe did not request a slide.")
		return

	var powerups := PowerUpSystem.new()
	root.add_child(powerups)
	var emitted: Array[String] = []
	powerups.changed.connect(func(kind: String, _seconds: float) -> void: emitted.append(kind))
	powerups.activate("magnet")
	if not powerups.is_magnet_active():
		_fail("Magnet activation failed.")
		return
	powerups.activate("boost")
	if not powerups.is_boost_active():
		_fail("Boost activation failed.")
		return
	powerups.activate("shield")
	if not powerups.consume_shield():
		_fail("Shield charge was not consumed.")
		return
	if powerups.consume_shield():
		_fail("Shield charge was consumed more than once.")
		return
	powerups.apply_authoritative_state("magnet", 4.0)
	if not powerups.is_magnet_active() or powerups.seconds_left() != 4.0:
		_fail("Authoritative power-up state was not applied.")
		return
	powerups.tick(4.1)
	if powerups.is_magnet_active():
		_fail("Expired magnet remained active.")
		return
	print("GAMEPLAY_MODULES_SMOKE_OK input_swipes=3 powerups=3 network_state=1")
	quit(0)

func _fail(message: String) -> void:
	push_error("GAMEPLAY_MODULES_SMOKE_FAILED: " + message)
	quit(1)
