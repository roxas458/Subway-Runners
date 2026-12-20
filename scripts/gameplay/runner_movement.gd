extends Node
## Owns lane interpolation, vertical physics, jump and slide state for a runner.
signal crashed
signal movement_state_changed(animation: String, sliding: bool)

const LANE_WIDTH := 2.4
const GRAVITY := 24.0
const JUMP_VELOCITY := 9.0
const LANE_SMOOTHING := 13.0
const SLIDE_DURATION := 0.85

var runner: CharacterBody3D
var lane := 1
var forward_speed := 13.0
var sliding := false
var slide_timer := 0.0
var alive := true
var body_shape: CollisionShape3D
var visual: Node3D

func configure(owner: CharacterBody3D, collider: CollisionShape3D, character_visual: Node3D) -> void:
	runner = owner
	body_shape = collider
	visual = character_visual

func set_lane_delta(delta_lanes: int) -> void:
	lane = clampi(lane + delta_lanes, 0, 2)

func set_forward_speed(value: float) -> void:
	forward_speed = maxf(0.0, value)

func tick(delta: float, commands: Dictionary) -> void:
	if not is_instance_valid(runner) or not alive:
		return
	if not runner.is_on_floor():
		runner.velocity.y -= GRAVITY * delta
	elif runner.velocity.y < 0.0:
		runner.velocity.y = 0.0
	runner.velocity.z = -forward_speed
	runner.global_position.x = move_toward(runner.global_position.x, float(lane - 1) * LANE_WIDTH, LANE_SMOOTHING * delta)
	if bool(commands.get("jump", false)) and runner.is_on_floor() and not sliding:
		runner.velocity.y = JUMP_VELOCITY
		_set_animation("jump")
	if bool(commands.get("slide", false)) and runner.is_on_floor() and not sliding:
		_start_slide()
	if sliding:
		slide_timer -= delta
		if slide_timer <= 0.0:
			_stop_slide()
	elif runner.is_on_floor() and runner.velocity.y <= 0.0:
		_set_animation("run")
	runner.move_and_slide()

func stop_after_crash() -> void:
	alive = false
	_set_animation("fall")
	crashed.emit()

func apply_authoritative_state(authoritative_lane: int, speed: float, is_sliding: bool, animation: String) -> void:
	lane = clampi(authoritative_lane, 0, 2)
	forward_speed = maxf(0.0, speed)
	if is_sliding and not sliding:
		_start_slide()
	elif not is_sliding and sliding:
		_stop_slide()
	if is_instance_valid(visual):
		_set_animation(animation)

func _start_slide() -> void:
	sliding = true
	slide_timer = SLIDE_DURATION
	if is_instance_valid(body_shape) and body_shape.shape is CapsuleShape3D:
		(body_shape.shape as CapsuleShape3D).height = 0.9
		body_shape.position.y = 0.45
	_set_animation("slide")
	movement_state_changed.emit("slide", true)

func _stop_slide() -> void:
	sliding = false
	if is_instance_valid(body_shape) and body_shape.shape is CapsuleShape3D:
		(body_shape.shape as CapsuleShape3D).height = 1.65
		body_shape.position.y = 0.83
	_set_animation("run")
	movement_state_changed.emit("run", false)

func _set_animation(animation: String) -> void:
	if is_instance_valid(visual):
		visual.set_mode(animation)
